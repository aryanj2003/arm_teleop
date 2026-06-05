# Aria Live SLAM Viewer Runbook (No VRS Needed)

This runbook is for live visualization while wearing the glasses.

It launches:
- Live stereo SLAM camera stream
- Live disparity/depth estimate
- Live accumulated point map + trajectory window

## Important reality check

For Aria Gen1, official MPS semi-dense point cloud is generated from VRS via MPS processing, not as a native live stream topic.

This live viewer is a local workaround that reconstructs a map from streamed SLAM stereo frames in real time.

## Files

- Live viewer script: `aria_pointcloud/live_slam_pointcloud_viewer.py`
- One-command launcher: `run_aria_live_slam_viewer.sh`

## 1) Start from repo root

```bash
cd /home/aryan/cartron
```

## 2) Recommended launch command (USB)

```bash
sudo bash run_aria_live_slam_viewer.sh --stop-previous
```

You should see two windows:
- `Aria Live Stereo/Depth`
- `Aria Live Map`

Quit with `q` or `Esc`.

## 3) Optional tuning

Higher map density:

```bash
sudo bash run_aria_live_slam_viewer.sh \
  --stop-previous \
  --cloud-stride 5 \
  --max-global-points 180000
```

Closer/farther depth range:

```bash
sudo bash run_aria_live_slam_viewer.sh \
  --stop-previous \
  --min-depth-m 0.3 \
  --max-depth-m 8.0
```

If stereo is unstable, try:

```bash
sudo bash run_aria_live_slam_viewer.sh \
  --stop-previous \
  --num-disparities 128 \
  --block-size 9
```

## 4) Direct Python launch (advanced)

If your USB/NCM route is already configured:

```bash
source aria_env/bin/activate
python aria_pointcloud/live_slam_pointcloud_viewer.py --interface usb --stop-previous
```

## 5) Troubleshooting

- If no stream arrives:
  - Keep your Windows Admin PowerShell `usbipd` attach watcher running.
  - Re-run the launcher.
- If map is sparse:
  - Move slightly slower and include textured surfaces.
  - Increase lighting.
- If windows do not appear:
  - Check `DISPLAY`/GUI forwarding in your environment.
