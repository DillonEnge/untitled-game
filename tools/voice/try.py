#!/usr/bin/env python3
"""Asks a running llama-server all of test.json as the game does, and says how much of it is right.

  try.py PORT [taught] [second|third] [HEARD.json]      taught: the model has the add-on. second, third: test2.json or test3.json instead. HEARD.json: what a recognizer made of each order, instead
"""
import json, re, sys, time, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ENGINE = (HERE.parents[1] / "voice/engine.gd").read_text()
taught = "taught" in sys.argv


def block(name):
    return re.search(name + r' := """(.*?)"""', ENGINE, re.S).group(1)


def ask(port, scene, grammar, said):
    talk = [{"role": "system", "content": re.search(r'const TAUGHT := "(.*?)"', ENGINE).group(1) if taught else block("SYSTEM")}]
    if not taught:
        for one, answer in re.findall(r'^\t\[("(?:.*?)"), ("(?:.*?)")\],$', ENGINE, re.M):
            talk += [{"role": "user", "content": block("SCENE") + "\n\nCommander: " + json.loads(one)}, {"role": "assistant", "content": json.loads(answer)}]
    talk.append({"role": "user", "content": scene + "\n\nCommander: " + said})
    body = {"messages": talk, "temperature": 0, "max_tokens": 200, "cache_prompt": True, "chat_template_kwargs": {"enable_thinking": False}, "grammar": grammar}
    request = urllib.request.Request(f"http://127.0.0.1:{port}/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    start = time.time()
    return json.load(urllib.request.urlopen(request, timeout=60))["choices"][0]["message"]["content"], time.time() - start


def right(answer, want, kind):
    """Every wanted line is there and in order, and nothing else but a hold at the end, or for an idea one more line."""
    lines = [l for l in answer.split("\n") if l.startswith(("- ", "then "))]
    left, at = list(lines), -1
    for one in want:
        free, wait = one.startswith("~"), one.startswith("then ")
        rule = re.compile((r"then " if wait else r"(- |then )") + "(" + one.lstrip("~").removeprefix("then ") + r")$")
        hit = next((l for l in left if rule.match(l) and (free or lines.index(l) > at)), None)
        if hit is None:
            return False
        at = at if free else lines.index(hit)
        left.remove(hit)
    left = [l for l in left if not l.endswith(": hold")]
    return len(left) <= (1 if kind == "i" else 0)


assert right("- Alpha: move to here\nthen Alpha: hold\nsay: x", ["Alpha: move to here"], "s")
assert not right("- Alpha: move to here\n- Alpha: get out\nsay: x", ["Alpha: move to here"], "s")
assert not right("- a: x\n- b: y", ["a: x", "then b: y"], "s")


def main():
    data = json.loads((HERE / ("test3.json" if "third" in sys.argv else "test2.json" if "second" in sys.argv else "test.json")).read_text())
    heard = json.load(open(sys.argv[-1])) if sys.argv[-1].endswith(".json") else None
    score, times, wrong = {"s": [0, 0], "i": [0, 0], "n": [0, 0]}, [], []
    ask(sys.argv[1], *data["situations"][0].values(), "hello")
    for number, (scene, kind, said, want) in enumerate(data["orders"]):
        for text in heard[number] if heard else [said]:
            answer, took = ask(sys.argv[1], data["situations"][scene]["text"], data["situations"][scene]["grammar"], text)
            good = right(answer, want, kind)
            score[kind][0] += good
            score[kind][1] += 1
            times.append(took)
            if not good:
                wrong.append(f"  {text}\n      {answer.strip()}".replace("\n-", " ; -").replace("\nthen", " ; then").replace("\nsay", " ; say"))
    times.sort()
    print("\n".join(wrong))
    print(f"steps {score['s'][0]}/{score['s'][1]}, ideas {score['i'][0]}/{score['i'][1]}, nothing ordered {score['n'][0]}/{score['n'][1]}, middle {times[len(times) // 2]:.2f} s, slowest {times[-1]:.2f} s")


if __name__ == "__main__":
    main()
