#!/usr/bin/env python3
"""Trains the small add-on that teaches Qwen3.5-4B the orders of this game. VOICE_PLAN.md has the whole way.

  train.py MODEL_FOLDER DATA.jsonl OUT_FOLDER [EPOCHS] [LIMIT or 0] [FROM]      FROM: an earlier add-on to go on from
"""
import json, math, random, re, sys, time
from pathlib import Path

import torch
from peft import LoraConfig, PeftModel, get_peft_model
from transformers import AutoModelForCausalLM, AutoTokenizer

BATCH, RATE, RANK = 8, 1.5e-4, 16
# The text the game sends first, word for word.
ENGINE = (Path(__file__).resolve().parents[2] / "voice/engine.gd").read_text()
SYSTEM = re.search(r'const TAUGHT := "(.*?)"', ENGINE, re.S).group(1)


def solve(system, right, **_):
    """torch.linalg.solve_triangular for a lower triangle with ones on its diagonal. Intel cards have none, and it would run on the
    processor. It solves the upper half, takes that out of the lower half, and solves that."""
    size = system.shape[-1]
    if size <= 8:
        # The part below the diagonal, raised to its size, is zero, so this product is exact. Any larger and the powers grow too big.
        lower = system.tril(-1)
        twice = lower @ lower
        out = right - lower @ right
        out = out + twice @ out
        return out + twice @ (twice @ out)
    half = size // 2
    top = solve(system[..., :half, :half], right[..., :half, :])
    low = solve(system[..., half:, half:], right[..., half:, :] - system[..., half:, :half] @ top)
    return torch.cat([top, low], -2)


def prompt(tok, scene, said):
    talk = [{"role": "system", "content": SYSTEM}, {"role": "user", "content": scene + "\n\nCommander: " + said}]
    return tok.apply_chat_template(talk, tokenize=False, add_generation_prompt=True, enable_thinking=False)


def main():
    folder, data, out = sys.argv[1:4]
    epochs = float(sys.argv[4]) if len(sys.argv) > 4 else 2.0
    device = "xpu" if torch.xpu.is_available() else "cuda" if torch.cuda.is_available() else "cpu"
    if device == "xpu":
        torch.linalg.solve_triangular = solve
    random.seed(1)
    torch.manual_seed(1)
    tok = AutoTokenizer.from_pretrained(folder)
    rows = [json.loads(line) for line in open(data)]
    random.shuffle(rows)
    if len(sys.argv) > 5 and int(sys.argv[5]):
        rows = rows[:int(sys.argv[5])]
    sets = []
    for row in rows:
        ask = tok(prompt(tok, row["scene"], row["said"]), add_special_tokens=False).input_ids
        answer = tok(row["answer"] + "<|im_end|>", add_special_tokens=False).input_ids
        sets.append((ask + answer, len(ask)))
    print(len(sets), "examples,", sum(len(s) for s, _ in sets) // len(sets), "tokens each", flush=True)
    # Kernels would be code fetched from a stranger and run here.
    model = AutoModelForCausalLM.from_pretrained(folder, dtype=torch.bfloat16, attn_implementation="sdpa", use_kernels=False).to(device)
    model.config.use_cache = False
    model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.enable_input_require_grads()
    # Not the linear attention: the converter for llama.cpp puts its parts in another order.
    if len(sys.argv) > 6:
        model = PeftModel.from_pretrained(model, sys.argv[6], is_trainable=True)
    else:
        model = get_peft_model(model, LoraConfig(r=RANK, lora_alpha=RANK * 2, lora_dropout=0.05, target_modules=r".*(self_attn\.(q|k|v|o)_proj|mlp\.(gate|up|down)_proj)", task_type="CAUSAL_LM"))
    model.print_trainable_parameters()
    # Without this the checkpoints do nothing, and a card with 16 GB is full at once.
    model.train()
    weights = [p for p in model.parameters() if p.requires_grad]
    best = torch.optim.AdamW(weights, lr=RATE, weight_decay=0.01)
    steps = math.ceil(len(sets) * epochs / BATCH)
    plan = torch.optim.lr_scheduler.LambdaLR(best, lambda s: min(1.0, (s + 1) / 30) * 0.5 * (1 + math.cos(math.pi * min(1.0, s / steps))))
    order, start, shown = [], time.time(), 0.0
    for step in range(steps):
        while len(order) < BATCH:
            # Of like length together, so little is filled up.
            fresh = list(range(len(sets)))
            random.shuffle(fresh)
            groups = [sorted(fresh[i:i + 64], key=lambda k: len(sets[k][0])) for i in range(0, len(fresh), 64)]
            batches = [g[i:i + BATCH] for g in groups for i in range(0, len(g), BATCH)]
            random.shuffle(batches)
            order += [k for b in batches for k in b]
        batch, order = [sets[k] for k in order[:BATCH]], order[BATCH:]
        long = max(len(s) for s, _ in batch)
        ids = torch.full((BATCH, long), tok.pad_token_id)
        want = torch.full((BATCH, long), -100)
        there = torch.zeros((BATCH, long), dtype=torch.long)
        for i, (s, head) in enumerate(batch):
            # Filled up in front, so that all answers end together.
            ids[i, long - len(s):] = torch.tensor(s)
            want[i, long - len(s) + head:] = torch.tensor(s[head:])
            there[i, long - len(s):] = 1
        # Only the answers are learned, so only their end of the output is worked out.
        keep = max(len(s) - head for s, head in batch) + 1
        seen = model(input_ids=ids.to(device), attention_mask=there.to(device), position_ids=(there.cumsum(1) - 1).clamp(min=0).to(device), logits_to_keep=keep).logits
        loss = torch.nn.functional.cross_entropy(seen[:, :-1].float().flatten(0, 1), want[:, 1 - keep:].to(device).flatten(), ignore_index=-100)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(weights, 1.0)
        best.step()
        plan.step()
        best.zero_grad()
        shown += loss.item()
        if (step + 1) % 10 == 0:
            print(f"{step + 1}/{steps} loss {shown / 10:.3f} {(time.time() - start) / (step + 1):.2f} s a step", flush=True)
            shown = 0.0
    model.save_pretrained(out)


if __name__ == "__main__":
    main()
