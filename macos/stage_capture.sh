set -eu
for arch in $ARCHS; do
  stage="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Helpers/capture-$arch"
  /usr/bin/python3 "$PROJECT_DIR/../tool/stage_capture.py" "macos-$arch.tar.gz" "$stage" "$PROJECT_DIR/../build/capture/cache"
done
