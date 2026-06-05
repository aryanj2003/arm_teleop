# VR Teleoperation (Zero-Lag Pipeline)

Control the physical Piper robot arm using a VR headset over a dual-machine network setup.

## Windows Laptop (VR Machine)
Run in three terminals:

1. Start VR Controller Sync:
```bash
python /home/aryan/arm_teleop/vr_teleop/vr_udp_sender.py
```

2. Start VR-to-Robot Bridge:
```bash
python /home/aryan/arm_teleop/vr_teleop/vr_piper_bridge.py --ros --grpc --grpc-host 10.131.184.135
```

3. Start RViz Visualization (optional):
```bash
ros2 launch /home/aryan/arm_teleop/vr_teleop/launch_piper_rviz.py
```

## Linux Laptop (Arm Control Machine)
Start slave controller:
```bash
python slave.py
```
