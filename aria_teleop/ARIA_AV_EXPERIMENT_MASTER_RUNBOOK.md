# Aria + AV Camera Experiment Master Runbook

This is the single source of truth for running Aria + robot/AV camera experiments.

Use this file instead of jumping between multiple docs.

## Scope
- Aria glasses connected to laptop A
- Robot/AV camera connected to robot computer B
- Goal: collect synchronized data, then generate side-by-side Aria vs ROS review video

## 1) One-Time Setup (Aria Laptop)

From repo root:

```bash
python3 -m venv aria_env
source aria_env/bin/activate
python -m pip install --upgrade pip
python -m pip install \
  projectaria-client-sdk==2.3.0 \
  projectaria-tools==2.1.2 \
  projectaria_eyetracking==1.0 \
  opencv-python matplotlib numpy pandas scipy PyYAML
```

If `projectaria_eyetracking==1.0` is unavailable:

```bash
python -m pip install git+https://github.com/facebookresearch/projectaria_eyetracking.git
```

Import test:

```bash
source aria_env/bin/activate
python - <<'PY'
import aria.sdk as aria
from projectaria_tools.core import calibration
print("OK: Aria SDK imports")
PY
```

## 2) Preflight Before Every Experiment

## 2.1 Time Sync (both machines)

Run on Aria laptop and robot computer:

```bash
sudo chronyc tracking
sudo chronyc sources -v
date -u +"%Y-%m-%d %H:%M:%S.%N UTC"
```

Pass:
- `Leap status: Normal`
- valid source on both machines

## 2.2 Aria USB/NCM sanity (Aria laptop)

```bash
lsusb | grep -Ei "aria|facebook|oculus"
ip -br link
```

Expected during streaming: interface `aria` or `usb0` appears.

## 3) Start Recording (Split Two-Computer Setup)

Use a visible sync cue (`3,2,1` + clap/hand wave) before task motion.

## 3.1 Robot Computer (camera + rosbag)

If your robot workspace exists:

```bash
cd ~/sensor_ws
source install/setup.bash
ros2 launch spinnaker_camera_driver two_cameras.launch.py
```

Record bag in another terminal:

```bash
source /opt/ros/humble/setup.bash
cd <output_parent_dir>
ros2 bag record -o case_bag_$(date +%Y%m%d_%H%M%S) /cam_0/image_raw /cam_0/camera_info
```

## 3.2 Aria Laptop (glasses recording)

```bash
cd /home/aryan/cartron
source aria_env/bin/activate
./record_case1_aria_only.sh -- --gaze-source open-model --gaze-model-device cpu
```

Stop Aria and rosbag near the same time after test motion ends.

## 4) Required Aria Output Files (Pass/Fail Check)

In the created Aria session folder (`recordings/.../aria/aria_eye_...`) confirm:
- `gaze_stream.csv`
- `rgb_overlay.avi`
- `rgb_overlay_frames.csv`

If these exist and are non-empty, Aria side is good.

## 5) Copy Bag to Aria Laptop (if needed)

```bash
scp -r <robot_user>@<robot_ip>:<robot_bag_dir> /home/aryan/cartron/
```

## 6) Build Side-by-Side Review Video

```bash
python3 /home/aryan/cartron/aria_teleop/align_aria_and_rosbag.py \
  --stationary-review \
  --aria-csv <ARIA_SESSION_DIR>/gaze_stream.csv \
  --aria-video <ARIA_SESSION_DIR>/rgb_overlay.avi \
  --rosbag-dir <ROSBAG_DIR> \
  --output-dir <OUTPUT_DIR> \
  --transform-mode affine \
  --auto-affine-gaze-fit \
  --sync-basis epoch
```

Main result:
- `<OUTPUT_DIR>/aria_ros_side_by_side_affine.mp4`

## 7) Fast Troubleshooting

## 7.0 Time looks "wrong" even though NTP is enabled

If one machine shows e.g. `3:14 PM` and another/NTP server shows `5:14 PM`,
this is usually timezone difference (not bad sync).

Run:

```bash
timedatectl
date
date -u
chronyc tracking
```

Interpretation:
- `System clock synchronized: yes` and `NTP service: active` means sync is fine.
- Local time can differ by timezone (e.g., PDT vs CDT is 2 hours).
- Compare UTC/epoch when validating cross-machine sync.

Optional epoch check on both machines:

```bash
date +%s.%N
```

## 7.1 Aria error 814

Error text:
- `Device started streaming over USB successfully, but could not connect ... 192.168.42.129`

Meaning:
- USB part started, but NCM/IP route handshake failed.

Check:

```bash
ip -br addr
ip route
ip route get 192.168.42.129
```

Important:
- Route to `192.168.42.129` must use `dev aria`
- Source IP should be `192.168.42.100` (not unrelated `192.168.x.x`)

If source IP is wrong (example: `src 192.168.2.x`), force-fix it:

```bash
sudo ip addr flush dev aria
sudo ip link set aria up
sudo ip addr add 192.168.42.100/24 dev aria
sudo ip route replace 192.168.42.129 dev aria src 192.168.42.100
ip route get 192.168.42.129
```

Expected:
- `dev aria`
- `src 192.168.42.100`

If still failing, collect immediate diagnostics right after failure:

```bash
ip -br link
ip -br addr
ip route
ip route get 192.168.42.129
```

## 7.2 No `aria` interface appears

```bash
sudo modprobe usbnet
sudo modprobe cdc_ncm
sudo modprobe rndis_host
sudo systemctl stop ModemManager
```

Replug glasses and re-check `ip -br link`.

Also verify glasses are visible on USB:

```bash
lsusb | grep -Ei "aria|facebook|oculus"
```

## 7.3 FLIR image looks wrong/unsupported encoding

Use debayer and view color topic:

```bash
source /opt/ros/humble/setup.bash
ros2 run image_proc debayer_node --ros-args \
  -r image_raw:=/flir_camera/image_raw \
  -r image_color:=/flir_camera/image_color
```

View `/flir_camera/image_color` in `rqt`.

## 8) Extra References (if needed)

- `aria_teleop/ROBOT_ARIA_EXPERIMENT_RUNBOOK.md`
- `aria_teleop/STATIONARY_GAZE_TEST_PROTOCOL.md`
- `aria_teleop/LAPTOP_FLIR_USB_ETHERNET_STREAM_TEST.md`
