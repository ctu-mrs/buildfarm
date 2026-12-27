#!/bin/bash

set -e

trap 'last_command=$current_command; current_command=$BASH_COMMAND' DEBUG
trap 'echo "$0: \"${last_command}\" command failed with exit code $?"' ERR

REPOSITORY_NAME=$1

WORKSPACE=/tmp/workspace
COVERAGE=/etc/docker/coverage
COREDUMP=/etc/docker/coredump

## | ---------------- initialize the workspace ---------------- |

if [ ! -e $WORKSPACE/devel ]; then

  echo "$0: workspace not initialized, initializing"

  cd $WORKSPACE

  source /opt/ros/noetic/setup.bash
  catkin init

  catkin config --profile debug --cmake-args -DCMAKE_BUILD_TYPE=Debug
  catkin profile set debug

fi

echo "$0: installing dependencies using rosdep"

apt-get update

# retried: one unreachable source fails the whole update, e.g. "HTTP Error 503: Service Unavailable" from github.io
for i in 1 2 3 4; do rosdep update --include-eol-distros --rosdistro=noetic && break; [ $i -lt 4 ] || exit 1; echo "$0: rosdep update failed, retrying"; sleep 5; done

rosdep install -y -v --rosdistro=noetic --from-path $WORKSPACE/src

## | ------------------- build the workspace ------------------ |

echo "$0: building the workspace"

cd $WORKSPACE

catkin build --limit-status-rate 0.2 --cmake-args -DCOVERAGE=true -DMRS_ENABLE_TESTING=true
catkin build --limit-status-rate 0.2 --cmake-args -DCOVERAGE=true -DMRS_ENABLE_TESTING=true --catkin-make-args tests

source $WORKSPACE/devel/setup.bash

## | --- run tests an all ros packages within the repository -- |

cd $WORKSPACE/src/$REPOSITORY_NAME
ROS_DIRS=$(find . -name package.xml -printf "%h\n")

FAILED=0

for DIR in $ROS_DIRS; do
  cd $WORKSPACE/src/$REPOSITORY_NAME/$DIR
  catkin test --limit-status-rate 0.2 --this -p 1 -s || FAILED=1
done

echo "$0: tests finished"

# rostest writes the output of the test nodes only into the ROS logs, which go away with the container: keep them in the mounted workspace for the workflow to upload
if [[ "$FAILED" -ne 0 ]]; then
  mkdir -p $WORKSPACE/test_logs
  cp -r ~/.ros/log $WORKSPACE/test_logs/ros || echo "$0: no ROS logs to keep"
  # the "latest" links point into /root, which the upload on the runner cannot read
  find $WORKSPACE/test_logs -type l -delete
fi

## | ---------------------- save coverage --------------------- |

if [[ "$FAILED" -eq 0 ]]; then

  echo "$0: storing coverage data"

  # gather all the coverage data from the workspace
  lcov --capture --directory ${WORKSPACE} --output-file /tmp/coverage.original || echo "Failed to gather coverage"

  # filter out unwanted files, i.e., test files
  lcov --remove /tmp/coverage.original "*/test/*" --output-file /tmp/coverage.removed || echo "$0: coverage tracefile is empty"

  # extract coverage data for the source folder of the workspace
  lcov --extract /tmp/coverage.removed "$WORKSPACE/src/*" --output-file $COVERAGE/$REPOSITORY_NAME.info || echo "$0: coverage tracefile is empty"

fi

exit $FAILED
