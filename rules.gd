class_name Rules
extends SimulatedIdentity

# Working defaults for values PLAN.md left open. Change here.
const TABLE_HX := 12.0
const TABLE_HZ := 7.0
const GLASS_H := 4.2
const RIVER_HZ := 6.0
const CAM_H := 20.0
const CAM_FOV := 55.0
const CAM_OUT := 11.0
const CAM_PAN := 10.0
const RESPAWN := 5.0
const START_SOLDIERS := 2
const DEPOSIT_COUNT := 8
const CARRY_CAP := 1
const MACHINE_HP := 50
const GEN_BOTH := 8.0
const GEN_SOLID := 14.0
const HEART_HP := 100
const DOME_RANGE := 8.0
const DOME_AMMO := 8
const BOW_CHARGE := 0.8
const MISSILE_ENGAGE := 0.6
const WEATHER_SEC := 20.0
const RAIN_SLOW := 0.8
const SOLDIER_SPEED := 4.0
const SOLDIER_HP := 3
const MINE_RANGE := 1.6
const BASE_RANGE := 2.4
const REACH := 2.2
const BOW_DAMAGE := 25
const SHOT_DAMAGE := 1

var weather := 0
var weather_left := 20.0
var weather_changes := 0
var setup_done := false
