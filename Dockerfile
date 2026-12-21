# Outram (ICRA 2024): one-shot LiDAR global localization via triangulated scene graphs.
# ROS 1 Noetic (Ubuntu 20.04, the authors' platform) + Ceres 2.1.0 built from source
# (the code uses ceres::Manifold, which Ubuntu 20.04's Ceres 1.14 lacks).
#
# Build:
#   docker build -t osrr/pamphlett__outram:demo .
#
# Data: the authors' MCD ntu_night_13 sample (data.zip, 3.0 GB, Google Drive link in README.md).
# Unzip it so that <data>/bin, <data>/label, <data>/semantic_cluster_map, <data>/pose.txt exist.
#
# Run the headless demo (no RViz; evaluates FRAMES scans starting at BEGIN, prints per-frame
# errors, the success rate with the paper's criterion e_t < 5 m and e_r < 10 deg, and
# "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --cpus=3 -v <data>:/data:ro osrr/pamphlett__outram:demo
#   docker run --rm --cpus=3 -v <data>:/data:ro -e FRAMES=0 osrr/pamphlett__outram:demo   # whole sequence
#
# Environment variables: FRAMES (default 200; 0 = all scans), BEGIN (default 0),
# PASS_RATE (default 90, percent of frames that must localize), OUTRAM_OUT (output dir,
# default: a fresh temporary directory).

FROM ros:noetic-perception-focal

ENV DEBIAN_FRONTEND=noninteractive

# The image's ROS apt source (snapshots.ros.org) answers 403: use packages.ros.org with the current key.
RUN rm -f /etc/apt/sources.list.d/ros1-snapshots.list \
    && apt-get update && apt-get install -y --no-install-recommends curl ca-certificates \
    && curl -fsSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key \
       -o /usr/share/keyrings/ros-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros/ubuntu focal main" \
       > /etc/apt/sources.list.d/ros1-latest.list \
    && apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git libeigen3-dev libboost-all-dev \
        libgoogle-glog-dev libgflags-dev libsuitesparse-dev libatlas-base-dev \
        ros-noetic-eigen-conversions ros-noetic-cv-bridge ros-noetic-pcl-ros \
        python3-catkin-tools \
    && rm -rf /var/lib/apt/lists/*

# Ceres >= 2.1.0 (README requirement)
ARG CERES_VERSION=2.1.0
RUN git clone --depth 1 -b ${CERES_VERSION} https://github.com/ceres-solver/ceres-solver.git /tmp/ceres \
    && cmake -S /tmp/ceres -B /tmp/ceres/build -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF -DBUILD_DOCUMENTATION=OFF \
    && cmake --build /tmp/ceres/build -j3 && cmake --install /tmp/ceres/build \
    && rm -rf /tmp/ceres && ldconfig

# PMC (max clique): under catkin_make the package's CMakeLists configures the download into
# <build>/outram/pmc-download (-> <build>/outram/pmc-src) but runs it in, and adds, <build>/pmc-download
# and <build>/pmc-src (README: "mv pmc-src/ ../../../build/"). Pre-clone it to <build>/pmc-src, pinned
# to the last commit before the paper (2023-08-20).
ARG PMC_COMMIT=ebc296c2710f8ae9e89b7cc78d73ff6b1a651bd6
RUN git clone https://github.com/jingnanshi/pmc.git /catkin_ws/build/pmc-src \
    && git -C /catkin_ws/build/pmc-src checkout -q ${PMC_COMMIT}

COPY . /catkin_ws/src/outram
RUN . /opt/ros/noetic/setup.sh \
    && cd /catkin_ws && catkin_make -DCMAKE_BUILD_TYPE=Release -j3 \
    && chmod +x /catkin_ws/src/outram/docker/run_demo.sh

RUN useradd -m -s /bin/bash outram
USER outram
WORKDIR /home/outram
ENV ROS_HOME=/home/outram/.ros \
    ROSCONSOLE_STDOUT_LINE_BUFFERED=1 \
    PYTHONUNBUFFERED=1 \
    OMP_NUM_THREADS=3

CMD ["/catkin_ws/src/outram/docker/run_demo.sh"]
