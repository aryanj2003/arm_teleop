# Aria 3D Point Cloud Runbook (MPS SLAM)

This is the quick path to generate Aria environment point clouds using the built-in MPS SLAM workflow.

Script location:
- `aria_pointcloud/generate_aria_pointcloud.py`

## 1) Activate environment

From repo root:

```bash
cd /home/aryan/cartron
source aria_env/bin/activate
```

## 2) Install missing package (one-time)

`aria_mps` is provided by `projectaria-mps`:

```bash
python3 -m pip install --upgrade projectaria-mps
```

Verify:

```bash
which aria
which aria_mps
aria --help
aria_mps --help
```

## 3) Record a VRS on glasses

Use a profile that includes SLAM cameras + IMU (required for SLAM point cloud output).

List profiles (optional):

```bash
aria recording profiles
```

Start recording (default profile):

```bash
aria recording start
```

Or start with an explicit profile:

```bash
aria recording start --profile profile8
```

Stop recording:

```bash
aria recording stop
```

## 4) Pull VRS from glasses to this repo

Example:

```bash
mkdir -p /home/aryan/cartron/recordings/raw_vrs
adb shell ls -l /sdcard/recording
adb pull /sdcard/recording/<your_recording>.vrs /home/aryan/cartron/recordings/raw_vrs/
```

## 5) Generate point cloud (request MPS + export)

Run this once per VRS:

```bash
python aria_pointcloud/generate_aria_pointcloud.py \
  --vrs /home/aryan/cartron/recordings/raw_vrs/<your_recording>.vrs \
  --run-mps
```

Notes:
- This runs `aria_mps single -i <vrs> --features SLAM`.
- You will be prompted to authenticate with your Aria account.
- MPS output is created next to the VRS as `mps_<recording_name>_vrs/`.

## 6) Output files

The script writes:
- `pointcloud_<recording_stem>_<timestamp>/aria_semidense_filtered.ply`
- `pointcloud_<recording_stem>_<timestamp>/aria_semidense_filtered.csv`

These are filtered using:
- `inv_dist_std <= 0.005`
- `dist_std <= 0.01`

## 7) Useful options

No MPS request (if MPS outputs already exist):

```bash
python aria_pointcloud/generate_aria_pointcloud.py \
  --vrs /home/aryan/cartron/recordings/raw_vrs/<your_recording>.vrs
```

Tune filtering/downsampling:

```bash
python aria_pointcloud/generate_aria_pointcloud.py \
  --vrs /home/aryan/cartron/recordings/raw_vrs/<your_recording>.vrs \
  --run-mps \
  --inv-dist-std-max 0.005 \
  --dist-std-max 0.01 \
  --max-points 500000
```
