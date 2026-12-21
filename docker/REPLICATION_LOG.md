---
venue: ICRA
year: 2024
repo: Pamphlett__Outram
url: https://github.com/Pamphlett/Outram
commit: 54a3419
paper: "Outram: One-shot Global Localization via Triangulated Scene Graph and Global Outlier Pruning"
languages: C++ (ROS 1 catkin package)
ros: ROS 1 Noetic
upstream_docker: none
replication_files: Dockerfile, docker/run_demo.sh, docker/headless_params.yaml, docker/evaluate.py, docker/stamp.py
base_image: ros:noetic-perception-focal
gpu_required: "no"
data: "downloaded: the authors' MCD ntu_night_13 sample (data.zip, 3.2 GB; 2337 scans + labels, poses, semantic cluster map) from the README's Google Drive link"
demo: "headless run of the unmodified global_localization node (no RViz) on every scan of MCD NTU 13: one-shot localization of each scan against the semantic cluster map, success rate (e_t < 5 m and e_r < 10 deg), ATE/ARE over successes and per-frame time compared with Table II"
run_command: "docker build -t osrr/pamphlett__outram:demo . && docker run --rm --cpus=3 -e NVIDIA_VISIBLE_DEVICES=void -e FRAMES=0 -v <data>:/data:ro osrr/pamphlett__outram:demo"
result: partial
result_detail: "MCD NTU 13 (the released sequence), all 2337 scans, 2 runs: 99.44 % and 99.36 % localized (2324 and 2322; paper Table II 95.42 %), ATE 0.396/0.398 m and ARE 1.809/1.814 deg over successes (Table II average over six sequences 0.40 m / 1.83 deg); 650-739 ms/frame mean, 254-290 ms median on 3 CPUs (paper 306.8 ms on an i9-13900)"
fixes: "Ceres 2.1.0 built from source (code uses ceres::Manifold, Ubuntu 20.04 ships 1.14); PMC pre-cloned into <build>/pmc-src and pinned to ebc296c (2023-08-20), since CMakeLists downloads it to pmc-download/pmc-src but adds build/pmc-src (README's manual mv step); ROS apt source switched to packages.ros.org with the current key; headless parameters (enable_visualization false, data paths to /data) loaded after the upstream YAML; stdin from /dev/null so the per-frame getchar() does not block; OMP_NUM_THREADS=3"
image_size: 4.24 GB
build_minutes: 12
work_minutes: 95
date: "2026-12-21"
---

## Summary

Partial (downgraded from success, see the reviewer note at the end). Outram localizes a single semantically labelled LiDAR scan in a prebuilt map of
car / tree-trunk / pole clusters: it matches triangles of cluster centroids (triangulated scene
graph) between scan and map, prunes the correspondences with a maximum clique and solves the pose
with a TEASER-style GNC-TLS solver. The authors released one localization sequence, MCD
ntu_night_13 (2337 scans with point-wise labels, ground-truth poses and the semantic cluster map),
which is one of the six columns of the paper's Table II. The unmodified node was run headless on
all 2337 scans, twice, in a ROS Noetic container with 3 CPUs.

| Metric (MCD NTU 13) | Paper (Table II) | Run 1 | Run 2 |
| --- | --- | --- | --- |
| Successful global localization rate (e_t < 5 m, e_r < 10 deg) | 95.42 % | 99.44 % (2324/2337) | 99.36 % (2322/2337) |
| ATE over successful frames | 0.40 m (average over all six sequences) | 0.396 m | 0.398 m |
| ARE over successful frames | 1.83 deg (average over all six sequences) | 1.809 deg | 1.814 deg |
| Time per frame | 306.8 ms (i9-13900, average over all sequences) | mean 650 ms, median 254 ms (3 CPUs) | mean 739 ms, median 290 ms (3 CPUs) |

Sources: the paper's Table II; run 1 `run_full1.log` lines
16365-16370; run 2 `run_full2.log` lines 16365-16370.

## Repository

- Single catkin package `outram`, one executable `global_localization`
  (`examples/global_localization.cpp`), ROS used only for parameters and RViz publishers.
- Dependencies: PCL, OpenCV, Eigen, Boost, Ceres >= 2.1, OpenMP, PMC (downloaded by CMake from
  github.com/jingnanshi/pmc).
- The node prints, per frame, `Outram Translation Error = ... meter.` and `Rotational Error = ...
  deg.` (`examples/global_localization.cpp:500-503`) computed with `Eval::compute_adj_rpe`
  (`include/eval.hpp:29-41`), and counts a success with `translation_error < 5.0 &&
  rotation_error < 10.0` (`examples/global_localization.cpp:506-509`), the same criterion as
  the paper (Sec. IV). It never prints the success count, so `docker/evaluate.py` aggregates the
  per-frame lines.
- No upstream Dockerfile, no tests.

## Steps

1. Read README, CMakeLists, config, launch and the main node. Downloaded the paper (arXiv
   2309.08914) and extracted the text. Target: Table II, column MCD NTU 13 (the released
   sequence): Outram 95.42 % success; ATE 0.40 m, ARE 1.83 deg and 306.8 ms are given only as
   averages over all six sequences.
2. **Pass criterion, written before the first run** (in our working notes): full
   ntu_night_13 sequence (2337 scans), success rate >= 90 % (paper 95.42 %); ATE/ARE over successes
   reported against 0.40 m / 1.83 deg. It was not changed afterwards.
3. Data: the README's Google Drive file `data.zip` (3.0 GB shown, 3,236,870,521 bytes) downloaded
   with curl through drive.usercontent.google.com (no account needed). Contents: `bin/` and
   `label/` (2337 files each, the full NTU 13 sequence of Table I), `pose.txt` (2337 poses),
   `semantic_cluster_map/{cluster_map.pcd,covariances.bin}`, `GlobalFullMapSpar.pcd` (260 MB,
   visualization only, but the node exits if it is missing). Unpacked 6.0 GB; zip deleted.
4. Dockerfile on `ros:noetic-perception-focal` (the authors tested on Ubuntu 20.04). Ceres 2.1.0
   from source (`STDesc.cpp:2799` uses `ceres::EigenQuaternionManifold`; focal ships 1.14).
5. First build failed in `catkin_make`:
   `CMake Error at outram/CMakeLists.txt:81 (add_subdirectory): add_subdirectory given source
   "/catkin_ws/build/pmc-src" which is not an existing directory.` `CMakeLists.txt:76` writes the
   download project to `${CMAKE_CURRENT_BINARY_DIR}/pmc-download` (`<build>/outram/pmc-download`
   under catkin_make), and `configure_file` also expands `${CMAKE_CURRENT_BINARY_DIR}` in
   `pmc/pmc.CMakeLists.txt.in`, so the clone target is `<build>/outram/pmc-src`; but lines 78-82 run
   the download in, and add, `${CMAKE_BINARY_DIR}/...` (`<build>/pmc-download`, `<build>/pmc-src`),
   so nothing is cloned and line 81 fails. (Corrected at review: the first version of this log said
   the clone went to `<build>/pmc-download/pmc-src`.) The README works around it with a manual
   `mv pmc-src/ ../../../build/`. Fix:
   clone PMC into `/catkin_ws/build/pmc-src` before `catkin_make`, pinned to `ebc296c`
   (2023-08-20, last commit before the paper; master has 2025 commits). Second build OK
   (`catkin_make -j3`, 51 s; Ceres about 10 min, built with `-j3`).
6. Headless run: `docker/run_demo.sh` starts roscore, loads `config/global_localization.yaml`,
   then `docker/headless_params.yaml` (`enable_visualization: false`; data paths written as
   `/../../../data/...` because the node prefixes them with the package path), sets
   `step_stop`/`eva_frame_num`/`begin_index` from `FRAMES`/`BEGIN`, and runs the node with stdin
   from `/dev/null` (with `step_stop: true` it calls `getchar()` after every frame). No RViz.
   `docker/stamp.py` timestamps each output line for per-frame timing, `docker/evaluate.py` prints
   the summary and `[demo] RESULT: PASS|FAIL`.
7. Smoke test, 20 frames (`run_20.log`): 20/20 localized, ATE 0.121 m. Then `OMP_NUM_THREADS=3`
   was added to the image (OpenMP otherwise sizes its pools to the 16 host cores while the
   container has a 3-CPU quota). The source also calls `omp_set_num_threads(MP_PROC_NUM)` in
   `src/STDesc.cpp`; left as is.
8. Full sequence, run 1 (`run_full1.log`, 1523 s wall): PASS, 99.44 %. Run 2 (`run_full2.log`,
   1731 s wall): PASS, 99.36 %.
9. Check of the `step_stop` path with the final image (`run_5.log`, `FRAMES=5 BEGIN=1000`):
   5/5 localized, `RESULT: PASS`; `whoami` in the image gives `outram`.

## Result

Run 1 (`run_full1.log`, end):

```
[demo] frames evaluated: 2337
[demo] successful (e_t < 5 m, e_r < 10 deg): 2324 = 99.44 % (paper Table II, MCD NTU 13: 95.42 %)
[demo] ATE over successes: 0.396 m, ARE over successes: 1.809 deg (paper Table II, average over all sequences: 0.40 m, 1.83 deg)
[demo] per-frame time (between frame headers): mean 650.4 ms, median 253.5 ms (paper Table II: 306.8 ms on an i9-13900; includes a 10 Hz loop_rate sleep)
[demo] wall time: 1523.0 s, 651.7 ms/frame including map loading and descriptor building (paper: 306.8 ms on an i9-13900)
[demo] RESULT: PASS (success rate 99.44 % vs threshold 90 %)
```

Run 2 (`run_full2.log`, end):

```
[demo] frames evaluated: 2337
[demo] successful (e_t < 5 m, e_r < 10 deg): 2322 = 99.36 % (paper Table II, MCD NTU 13: 95.42 %)
[demo] ATE over successes: 0.398 m, ARE over successes: 1.814 deg (paper Table II, average over all sequences: 0.40 m, 1.83 deg)
[demo] per-frame time (between frame headers): mean 739.1 ms, median 290.0 ms (paper Table II: 306.8 ms on an i9-13900; includes a 10 Hz loop_rate sleep)
[demo] wall time: 1731.0 s, 740.7 ms/frame including map loading and descriptor building (paper: 306.8 ms on an i9-13900)
[demo] RESULT: PASS (success rate 99.36 % vs threshold 90 %)
```

The 13 failed frames of run 1 (frame, e_t m, e_r deg): (258, 0.92, 12.15), (268, 25.88, 179.7),
(375, 0.42, 11.49), (378, 0.70, 10.31), (938, 1.38, 10.88), (949, 324.7, 80.93),
(954, 291.6, 174.5), (955, 323.3, 176.6), (1310, 0.25, 10.32), (1320, 301.1, 179.3),
(1324, 15.54, 171.3), (1362, 207.5, 25.21), (1380, 4.38, 17.89). Six of them are near misses
(translation < 1.4 m, rotation 10.3-12.2 deg); the others are wrong places. Run 2 failed on the same 13 frames plus 1307 (0.58 m, 11.33 deg)
and 1359 (232.9 m, 166.9 deg). 382 of the 2337 frames gave errors that differ between the two
runs by more than 1 mm or 0.01 deg, so the pipeline is not bit-deterministic (counted with a
short script comparing the per-frame lines of both logs).

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/Pamphlett__Outram.git
cd Pamphlett__Outram
docker build -t osrr/pamphlett__outram:demo .
# data: https://drive.google.com/file/d/1lDZZvgV0ZGQkLYVSw7MfgM2eFwg_ico-/view (data.zip, 3.0 GB)
unzip data.zip -d <data>          # gives <data>/bin, <data>/label, <data>/pose.txt, ...
docker run --rm --cpus=3 -v <data>:/data:ro osrr/pamphlett__outram:demo                # first 200 scans
docker run --rm --cpus=3 -v <data>:/data:ro -e FRAMES=0 osrr/pamphlett__outram:demo    # all 2337 scans (~25 min)
```

Options: `BEGIN`, `FRAMES` (0 = all), `PASS_RATE` (default 90), `OUTRAM_OUT` (output folder).

## Limitations / notes

- Only one of the six Table II sequences (MCD NTU 13) is public with the repo; the MulRan
  sequences and NTU 02 were not run. ATE, ARE and runtime in Table II are averages over all six
  sequences, so the comparison of those three numbers with NTU 13 alone is indicative only.
- Our success rate (99.44 %) is 4 points above the paper's 95.42 %. Are the released labels the
  same network predictions ([32]) used in the paper, or cleaner (e.g. ground-truth annotations,
  or a later model)? Not confirmed; the semantic cluster map and labels are taken as released.
  The cluster map file is dated 2023-08-29, the folder 2024-03-08.
- Baselines (STD, GOSMatch, Ankenbauer et al., Outram pure-geometric) were not run. The
  pure-geometric variant is available through `use_semantic: false` but was not evaluated.
- Runtime: mean 650 ms per frame on 3 CPUs vs 306.8 ms on a 24-core i9-13900; the time between
  frame headers includes the node's 10 Hz `loop_rate.sleep()` (only relevant for frames under
  100 ms) and label loading. Per-frame time varies widely (median 254 ms), driven by the number of
  correspondences (e.g. "Amount of Inliers" from ~4,000 to ~350,000).
- The node is single-shot per scan (no state between frames), yet the two runs differ on 382
  frames and in 2 successes. Is this OpenMP scheduling in the clustering, descriptor search or
  max-clique search? Not confirmed. Run 2 was slower (host load average about 7).
- The default `docker run` evaluates the first 200 scans (about 4 minutes); `FRAMES=0` is the
  full sequence used for the result.
- Build: `catkin_make -j3` and Ceres `cmake --build -j3`; every container run with `--cpus=3`
  and `-e NVIDIA_VISIBLE_DEVICES=void` (CPU only, no GPU needed). The image runs as the non-root
  user `outram`.
- Local working files (not in the repository): build logs `build.log`, `build2.log`; runs `run_20.log`,
  `run_full1.log`, `run_full2.log`; the unpacked data (6.0 GB).

## Reviewer note (2026-12-21)

Checked: `run_full1.log` and `run_full2.log` print 2324 = 99.44 % and 2322 = 99.36 % successful (e_t < 5 m, e_r < 10 deg), ATE 0.396 / 0.398 m and ARE 1.809 / 1.814 deg, `RESULT: PASS`. The paper's Table II gives 95.42 % for the MCD NTU 13 column (Outram row; NTU 02 is 99.65 %), and ATE 0.40 m / ARE 1.83 deg as averages over all six sequences.

**Downgraded from success to partial** (review rule: only some experiments were run): Table II covers six localization sequences and five methods; only NTU 13, the one sequence released with the repo, was run, and none of the baselines. On that sequence the success rate is about 4 points above the paper's, for reasons not established, and the two full runs differ by 2 scans.
