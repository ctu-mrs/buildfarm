ARG BASE_IMAGE=ctumrs/ros_noetic:latest
ARG PPA_VARIANT=stable

FROM ${BASE_IMAGE}

ARG PPA_VARIANT

RUN apt-get update && curl -sS --retry 4 --retry-connrefused https://ctu-mrs.github.io/ppa-${PPA_VARIANT}/add_ppa.sh | bash && \
    apt-get --no-install-recommends -y install ros-${ROS_DISTRO}-mrs-uav-system-full \
    gdb keyboard-configuration software-properties-common && \
    # needed for UVDAR and other software utilizing graphics and retried: fetching the PPA key from Launchpad sometimes fails with "Error: retrieving gpg key timed out."
    { n=0; until add-apt-repository -y ppa:kisak/kisak-mesa; do n=$((n+1)); [ $n -ge 4 ] && exit 1; echo "add-apt-repository failed, retrying"; sleep 5; done; } && \
    apt-get --no-install-recommends -y install \
    libgbm-dev libglx-mesa0 libgl1-mesa-dri wpan-tools iproute2 && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

CMD ["/ros_entrypoint.sh"]
