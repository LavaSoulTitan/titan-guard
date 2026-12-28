# Titan Guard

A 3D mech-versus-mech game made with Godot 4 for a Windows PC. Two players share one
screen, side by side, with an Xbox controller each.

This is the first playable test: plain shapes in a plain arena, to find out whether the
cameras and controls feel right. Proper mechs, weapons, sound and computer opponents come later.

## Play it
1. Open Godot 4.7.2, choose **Import**, and pick `project.godot` in this folder.
2. Switch on the controllers. The first one switched on is player 1.
3. Press **F5**. F11 makes it full screen.

| | Controller | Keyboard and mouse (player 1) |
|---|---|---|
| Move | Left stick | W A S D |
| Aim | Right stick | Mouse |
| Fire | RT | Left button |
| Jump | A | Space |
| Pause | START | Esc |

Up/down aiming is inverted (stick up looks down). Each player can change it on the main menu or the pause screen.

**SOUND** on the same screens switches between loud, medium, quiet and off.

With one controller, player 2 has it and player 1 uses the keyboard and mouse.

## Rules
Best of 3 rounds, 90 seconds each, 200 health. Knock the other mech out, or have more
health when the time runs out. Firing heats the gun; if it gets too hot it stops for 2 seconds.
An orange X shows where cover will stop your shot before it reaches the crosshair.

**1 PLAYER PRACTICE** has three targets that don't shoot back.
