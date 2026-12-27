class_name Rules
extends SimulatedIdentity

# Working defaults for values PLAN.md left open. Change here.
# A soldier is 1.2 tall. The table is about 100 soldiers long.
const TABLE_HX := 60.0
const TABLE_HZ := 32.0
const GLASS_H := 14.0
const RIVER_HZ := 30.0
const BASE_X := 50.0
# Each player's head and table camera share one seat outside the glass.
const CAM_H := 45.0
const CAM_OUT := 50.0
const CAM_FOV := 50.0
const SOLDIER_FOV := 70.0
const EYE_H := 1.15
# How near the pointer or crosshair a soldier must be to possess it.
const PICK_RANGE := 4.0
const HOP_ANGLE := 0.12
const RESPAWN := 5.0
const START_SOLDIERS := 2
const DEPOSIT_COUNT := 8
const CARRY_CAP := 1
const MACHINE_HP := 50
const GEN_BOTH := 8.0
const GEN_SOLID := 14.0
const HEART_HP := 100
const DOME_RANGE := 16.0
const DOME_AMMO := 8
const BOW_CHARGE := 0.8
const MISSILE_ENGAGE := 0.6
const WEATHER_SEC := 20.0
const RAIN_SLOW := 0.8
const SOLDIER_SPEED := 7.0
const SOLDIER_HP := 3
const MINE_RANGE := 2.5
const BASE_RANGE := 8.0
const REACH := 2.5
const BOW_DAMAGE := 25
const SHOT_DAMAGE := 1

var weather := 0
var weather_left := 20.0
var weather_changes := 0
var setup_done := false
