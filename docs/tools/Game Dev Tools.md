Mostafa Madadi | AI Engineer & Consultant | AI MADADI

# Guide to Choosing Game Development Tools

## 10 Tools for Building a 3D Game

### Want to build a 3D game with Claude Code or Codex?

Start with a small scene. For example, build a tunnel, then see how the game characters find their way when the path becomes blocked.

### The rock falls — now where does the character go?

The game's physics determines where the rock falls. For the character to find another route, the game must notify the pathfinding system that the tunnel is blocked and request a new path. In this example, the second route goes around the foot of the mountain.

Five tools you saw in the video

## From Building a Mountain to Finding a Path

For each part of the scene, choose only the tool that fits your engine and project language. The GitHub link for each project is next to its name.

### 1. [Jolt Physics](https://github.com/jrouwe/JoltPhysics) — [GitHub](https://github.com/jrouwe/JoltPhysics)

Motion and collision of objects

When a slab of rock falls from the top of the mountain, this library simulates its movement, rotation, and collision with the ground. If you are using Godot 4.4 or later, Jolt is also available inside the engine itself.

### 2. [Terrain3D](https://github.com/TokisanGames/Terrain3D) — [GitHub](https://github.com/TokisanGames/Terrain3D)

Shaping mountains and slopes in Godot 4

With this add-on you can sculpt the terrain's height and plant trees and grass on the slopes. For a tunnel that the player digs into the mountain themselves, see tool #4.

### 3. [Effekseer](https://github.com/effekseer/Effekseer) — [GitHub](https://github.com/effekseer/Effekseer)

Designing particle effects

Design the moment the rock collapses, along with dust and sparks. Explosions and magic are also common uses of this tool. To play effects in your game, you need an add-on or library compatible with your engine.

### 4. [Voxel Tools](https://github.com/Zylann/godot_voxel) — [GitHub](https://github.com/Zylann/godot_voxel)

Digging tunnels and changing terrain during gameplay

With this tool in Godot 4, you build the terrain out of small volume units called "voxels." By removing part of the mountain's volume, you can carve a tunnel whose roof stays in place.

### 5. [Recast Navigation](https://github.com/recastnavigation/recastnavigation) — [GitHub](https://github.com/recastnavigation/recastnavigation)

Pathfinding and group movement

In this suite, Recast builds a navigation mesh of walkable surfaces, Detour finds paths over it, and DetourCrowd helps with group movement and preventing characters from colliding with each other.

In the physics section of the video you can see two game examples. The island and mountain image is also taken from the [Terrain3D documentation](https://terrain3d.readthedocs.io/en/stable/).

Five additional recommendations

# Where do you start for the rest of the work?

### 6. [Material Maker](https://github.com/RodZill4/material-maker) — [GitHub](https://github.com/RodZill4/material-maker)

Creating stone and wood textures

By connecting several nodes you can build a texture. For example, for the tunnel wall, change the size of the veins and the color of the stone, and create multiple variations of the same texture.

### 7. [ozz-animation](https://github.com/guillaumeblanc/ozz-animation) — [GitHub](https://github.com/guillaumeblanc/ozz-animation)

Playing and blending skeletal animations

This C++ library lets you blend pre-made motions together. For example, when a character transitions from walking to running, the change in motion looks smoother.

### 8. [meshoptimizer](https://github.com/zeux/meshoptimizer) — [GitHub](https://github.com/zeux/meshoptimizer)

Making 3D models lighter

Through geometry simplification, you can create a lower-triangle version of distant rocks. Look at both versions from a distance and check whether the overall shape of the rock is preserved.

### 9. [FastNoise Lite](https://github.com/Auburn/FastNoiseLite) — [GitHub](https://github.com/Auburn/FastNoiseLite)

Generating a height map from noise

Take a noise value for each point of the terrain and convert it into a height. By changing the scale of the pattern, you can decrease or increase the distance between hills.

### 10. [Hazel](https://github.com/TheCherno/Hazel) — [GitHub](https://github.com/TheCherno/Hazel)

Learning game engine architecture

If you want to build your own engine, read the public source code of Hazel. To start, look for the answer to this question: how does the engine update the scene between two frames?

## Hands-on Exercise

## Build the Same Scene in Godot

For the first test, build the tunnel out of a few cubes and set up two routes to the flag. Godot 4's built-in AStar3D tool can find a path between the points you connect. For now, there is no need to install any add-on.

### Prompt for Claude Code or Codex

In Godot 4 with GDScript, build a simple 3D scene with a character, a mountain, a tunnel, and a flag. Create two routes from the starting point to the flag: a short route through the tunnel and a longer route around the mountain. Use simple shapes and built-in engine features.

With AStar3D, create a set of connected points for each route. The routes should share only the start and destination. Add three buttons: "Tunnel Open," "Tunnel Blocked," and "Both Routes Blocked." Whenever a state is selected, reset the character to the starting point, reposition obstacles to match the new state, enable the intermediate points of open routes and disable the intermediate points of blocked routes, then recalculate the path.

Show the selected path in color and move the character toward the flag. If no path is found, the character stays in place and the message "No route to the destination" is displayed.

Finally, explain how to run the scene, and state which of the states you actually tested and what the result was.

Check these three states at runtime:

| State | Expected result |
| --- | --- |
| Tunnel Open | Passes through the tunnel |
| Tunnel Blocked | Moves around the mountain |
| Both Routes Blocked | Stops and displays a message |

This exercise is designed to test route selection. If later you want the player to dig the terrain themselves, go to tool #4 and connect the terrain changes to the game's pathfinding as well.

## Summary of Tool Links

| # | Tool | Link |
| --- | --- | --- |
| 1 | Jolt Physics | https://github.com/jrouwe/JoltPhysics |
| 2 | Terrain3D | https://github.com/TokisanGames/Terrain3D |
| 3 | Effekseer | https://github.com/effekseer/Effekseer |
| 4 | Voxel Tools | https://github.com/Zylann/godot_voxel |
| 5 | Recast Navigation | https://github.com/recastnavigation/recastnavigation |
| 6 | Material Maker | https://github.com/RodZill4/material-maker |
| 7 | ozz-animation | https://github.com/guillaumeblanc/ozz-animation |
| 8 | meshoptimizer | https://github.com/zeux/meshoptimizer |
| 9 | FastNoise Lite | https://github.com/Auburn/FastNoiseLite |
| 10 | Hazel | https://github.com/TheCherno/Hazel |

Documentation link: https://terrain3d.readthedocs.io/en/stable/
