#!/bin/bash
set -e

echo "=== GFXBench Android APK Build Script (with Assets) ==="

export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export ANDROID_SDK=$HOME/android-sdk
export BUILD_TOOLS=$ANDROID_SDK/build-tools/35.0.0
export PLATFORM=$ANDROID_SDK/platforms/android-35
export ANDROID_JAR=$PLATFORM/android.jar

export PATH=$JAVA_HOME/bin:$BUILD_TOOLS:$PATH

PROJECT_DIR=/workspace/app_android
OUTPUT_DIR=/tmp/apk_build
NATIVE_LIBS_DIR=/tmp/native_libs

rm -rf $OUTPUT_DIR
mkdir -p $OUTPUT_DIR

echo "[1/10] Setting up dependencies..."

LIBS_DIR=$OUTPUT_DIR/libs
mkdir -p $LIBS_DIR

cp /root/android-sdk/cmdline-tools/latest/lib/external/com/google/code/gson/gson/2.10/gson-2.10.jar $LIBS_DIR/
cp /root/android-sdk/cmdline-tools/latest-2/lib/external/commons-io/commons-io/2.16.1/commons-io-2.16.1.jar $LIBS_DIR/
cp /tmp/greendao-2.1.0.jar $LIBS_DIR/
cp /tmp/libs/support-v4-19.0.0.jar $LIBS_DIR/
cp /tmp/libs/support-v13-19.0.0.jar $LIBS_DIR/

CLASSPATH="$ANDROID_JAR"
for jar in $LIBS_DIR/*.jar; do
    CLASSPATH="$CLASSPATH:$jar"
done
echo "  Classpath set up"

echo "[2/10] Merging resources with Python script..."

python3 /workspace/merge_resources.py

MERGED_RES_DIR=$OUTPUT_DIR/merged_res

echo "  Merged resource directories:"
ls $MERGED_RES_DIR/

echo "[3/10] Compiling and linking resources with aapt2..."

R_JAVA_DIR=$OUTPUT_DIR/r_java
mkdir -p $R_JAVA_DIR

LINKED_RES_APK=$OUTPUT_DIR/linked-res.apk

MANIFEST=$OUTPUT_DIR/AndroidManifest.xml
sed 's/<manifest xmlns:android/<manifest package="net.kishonti.gfxbench.v51000.corporate" xmlns:android/' \
    $PROJECT_DIR/src/main/AndroidManifest.xml > $MANIFEST

COMPILED_RES_ZIP=$OUTPUT_DIR/compiled_res.zip

$BUILD_TOOLS/aapt2 compile \
    --dir $MERGED_RES_DIR \
    -o $COMPILED_RES_ZIP

echo "  Compiled resources"

$BUILD_TOOLS/aapt2 link \
    -o $LINKED_RES_APK \
    --manifest $MANIFEST \
    -I $ANDROID_JAR \
    --java $R_JAVA_DIR \
    --auto-add-overlay \
    --extra-packages net.kishonti.benchui \
    --extra-packages net.kishonti.benchui.corporate \
    --extra-packages net.kishonti.customcomponents \
    --extra-packages net.kishonti.testfw \
    --extra-packages net.kishonti.systeminfo \
    --extra-packages net.kishonti.platform \
    $COMPILED_RES_ZIP

echo "  Generated R.java and linked resources"

find $R_JAVA_DIR -name "R.java" | head -5

echo "[4/10] Collecting and compiling Java sources..."

SRC_DIRS=(
    "$PROJECT_DIR/benchui-lib-corporate/src/main/java"
    "$PROJECT_DIR/benchui-lib/src/main/java"
    "$PROJECT_DIR/customcomponents/src/main/java"
    "$PROJECT_DIR/../frameworks/testfw/android/testfw-lib/src/main/java"
    "$PROJECT_DIR/../frameworks/systeminfo/android/systeminfo-lib/src/main/java"
    "$PROJECT_DIR/../frameworks/platform-utils/android/platform-utils-lib/src/main/java"
)

ALL_JAVA_FILES=$OUTPUT_DIR/all_java_files.txt
> $ALL_JAVA_FILES

for src_dir in "${SRC_DIRS[@]}"; do
    if [ -d "$src_dir" ]; then
        find "$src_dir" -name "*.java" >> $ALL_JAVA_FILES
    fi
done

R_JAVA_FILES=$(find $R_JAVA_DIR -name "R.java")
if [ -n "$R_JAVA_FILES" ]; then
    echo "$R_JAVA_FILES" >> $ALL_JAVA_FILES
fi

STUBS_DIR=$OUTPUT_DIR/stubs
mkdir -p $STUBS_DIR/net/kishonti/testfw
cat > $STUBS_DIR/net/kishonti/testfw/BuildConfig.java << 'BCEOF'
package net.kishonti.testfw;
public final class BuildConfig {
    public static final boolean DEBUG = true;
}
BCEOF
find $STUBS_DIR -name "*.java" >> $ALL_JAVA_FILES

JAVA_COUNT=$(wc -l < $ALL_JAVA_FILES)
echo "  Total Java files: $JAVA_COUNT"

JAVAC_OUTPUT=$OUTPUT_DIR/classes
mkdir -p $JAVAC_OUTPUT

$JAVA_HOME/bin/javac \
    -source 11 \
    -target 11 \
    -classpath "$CLASSPATH" \
    -d $JAVAC_OUTPUT \
    @$ALL_JAVA_FILES 2>&1 | tee $OUTPUT_DIR/javac_errors.txt

JAVAC_EXIT=${PIPESTATUS[0]}
if [ $JAVAC_EXIT -ne 0 ]; then
    echo "  javac FAILED. Checking errors..."
    ERROR_COUNT=$(grep -c "error:" $OUTPUT_DIR/javac_errors.txt || true)
    echo "  $ERROR_COUNT errors found"
    exit 1
fi

echo "  Java compilation successful"

echo "[5/10] Converting class files to DEX..."

DEX_OUTPUT=$OUTPUT_DIR/dex
mkdir -p $DEX_OUTPUT

ALL_CLASSES_JAR=$OUTPUT_DIR/all_classes.jar

cd $JAVAC_OUTPUT
$JAVA_HOME/bin/jar cf $ALL_CLASSES_JAR .
cd -

$BUILD_TOOLS/d8 \
    --lib $ANDROID_JAR \
    --output $DEX_OUTPUT \
    $ALL_CLASSES_JAR \
    $LIBS_DIR/gson-2.10.jar \
    $LIBS_DIR/commons-io-2.16.1.jar \
    $LIBS_DIR/greendao-2.1.0.jar \
    $LIBS_DIR/support-v4-19.0.0.jar \
    $LIBS_DIR/support-v13-19.0.0.jar

echo "  DEX files generated"
ls -la $DEX_OUTPUT/

echo "[6/10] Extracting resources from linked APK..."

RES_EXTRACT_DIR=$OUTPUT_DIR/extracted_res
mkdir -p $RES_EXTRACT_DIR

cd $RES_EXTRACT_DIR
$JAVA_HOME/bin/jar xf $LINKED_RES_APK
cd -

echo "  Extracted resources:"
ls -la $RES_EXTRACT_DIR/

echo "[7/10] Preparing assets directory..."

ASSETS_DIR=$OUTPUT_DIR/assets
rm -rf $ASSETS_DIR
mkdir -p $ASSETS_DIR

# --- 7a: Test list JSONs ---
echo "  Copying testlist JSONs..."
mkdir -p $ASSETS_DIR

# From gfxbench android resources
cp /workspace/gfxbench/resources/gfxbench/android/testlist_5.0.json $ASSETS_DIR/ 2>/dev/null || true
cp /workspace/gfxbench/resources/gfxbench/android/testlist_5.1.json $ASSETS_DIR/ 2>/dev/null || true
cp /workspace/gfxbench/resources/gfxbench/android/5.0/testlist_corporate.json $ASSETS_DIR/ 2>/dev/null || true
cp /workspace/gfxbench/resources/gfxbench/android/5.1/testlist_corporate.json $ASSETS_DIR/ 2>/dev/null || true

# From gfxbench50 GL resources
cp /workspace/gfxbench50/resources/gfxbench_gl/5.0/testlist_5.0.json $ASSETS_DIR/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/5.0/testlist_corporate.json $ASSETS_DIR/testlist_5.0_corporate.json 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/4.1/testlist_corporate.json $ASSETS_DIR/testlist_4.1_corporate.json 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/5.1/testlist_corporate.json $ASSETS_DIR/testlist_5.1_corporate.json 2>/dev/null || true

# From gfxbench50 Vulkan resources
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.0/testlist_corporate.json $ASSETS_DIR/testlist_vulkan_5.0_corporate.json 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.1/testlist_corporate.json $ASSETS_DIR/testlist_vulkan_5.1_corporate.json 2>/dev/null || true

echo "    Testlist files:"
ls $ASSETS_DIR/testlist*.json 2>/dev/null || echo "    (none found)"

# --- 7b: Config JSONs ---
echo "  Copying config JSONs..."
mkdir -p $ASSETS_DIR/config

# v4 GL configs
cp /workspace/gfxbench40/resources/gfxbench_gl/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 GL configs - 4.1
cp /workspace/gfxbench50/resources/gfxbench_gl/4.1/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 GL configs - 5.0
cp /workspace/gfxbench50/resources/gfxbench_gl/5.0/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 GL configs - 5.1
cp /workspace/gfxbench50/resources/gfxbench_gl/5.1/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 Vulkan configs - 5.0
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.0/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 Vulkan configs - 5.1
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.1/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

echo "    Config files: $(ls $ASSETS_DIR/config/*.json 2>/dev/null | wc -l)"

# --- 7c: Localization strings ---
echo "  Copying localization files..."
mkdir -p $ASSETS_DIR/localization
cp /workspace/frameworks/localization/translated/*.xml $ASSETS_DIR/localization/

echo "    Localization files: $(ls $ASSETS_DIR/localization/*.xml 2>/dev/null | wc -l)"

# --- 7d: Result detail viewer ---
echo "  Copying resultdetail files..."
mkdir -p $ASSETS_DIR/resultdetail
cp /workspace/frameworks/testfw/resultdetail/* $ASSETS_DIR/resultdetail/

echo "    Resultdetail files: $(ls $ASSETS_DIR/resultdetail/ 2>/dev/null | wc -l)"

# --- 7e: Test images ---
echo "  Copying test images..."
mkdir -p $ASSETS_DIR/images

# v4 GL images
cp /workspace/gfxbench40/resources/gfxbench_gl/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 GL images - 4.1
cp /workspace/gfxbench50/resources/gfxbench_gl/4.1/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 GL images - 5.0
cp /workspace/gfxbench50/resources/gfxbench_gl/5.0/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 GL images - 5.1
cp /workspace/gfxbench50/resources/gfxbench_gl/5.1/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 Vulkan images - 5.0
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.0/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 Vulkan images - 5.1
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.1/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

echo "    Image files: $(ls $ASSETS_DIR/images/*.png 2>/dev/null | wc -l)"

# --- 7f: Benchmark test data ---
echo "  Copying benchmark test data (ETC2/ETC1 textures only)..."

DATA_DIR=$ASSETS_DIR/data/gfx
mkdir -p $DATA_DIR

# Function to copy test data with only ETC2/ETC1 textures
copy_test_data() {
    local SRC_DIR=$1
    local TEST_NAME=$(basename "$SRC_DIR")
    local DST_DIR=$DATA_DIR/$TEST_NAME

    echo "    Processing $TEST_NAME..."
    mkdir -p $DST_DIR

    # Copy all non-image files and directories first
    for item in "$SRC_DIR"/*; do
        local basename=$(basename "$item")
        case "$basename" in
            images_ASTC|images_DXT1|images_DXT5|images_PVRTC4|images_PVRTC2)
                # Skip non-Android texture formats
                ;;
            images_ETC2|images_ETC1)
                # Copy ETC2/ETC1 textures
                cp -r "$item" "$DST_DIR/"
                ;;
            *)
                # Copy everything else (shaders, meshes, materials, animations, etc.)
                cp -r "$item" "$DST_DIR/"
                ;;
        esac
    done
}

# v4 test data
echo "  Copying v4 test data..."
for test_dir in /workspace/gfxbench-data40/data/gfx/*/; do
    copy_test_data "$test_dir"
done

# v5 test data - scene5_high
echo "  Copying v5 test data (scene5_high)..."
mkdir -p $DATA_DIR/scene5_high

# Copy scene5_high non-image content
for item in /workspace/gfxbench-data50/data/gfx/scene5_high/*; do
    basename=$(basename "$item")
    case "$basename" in
        engine|export|editor)
            # Handle these specially
            ;;
        *)
            cp -r "$item" "$DATA_DIR/scene5_high/"
            ;;
    esac
done

# Copy scene5_high/editor (small, contains scene data)
cp -r /workspace/gfxbench-data50/data/gfx/scene5_high/editor $DATA_DIR/scene5_high/

# Copy scene5_high/engine with only ETC2 textures
mkdir -p $DATA_DIR/scene5_high/engine
for item in /workspace/gfxbench-data50/data/gfx/scene5_high/engine/*; do
    basename=$(basename "$item")
    case "$basename" in
        images_ASTC|images_DXT5|images_DXT5_fast|images_888|images_888_fast)
            # Skip non-Android texture formats
            ;;
        images_ETC2|images_ETC2_fast)
            # Copy ETC2 textures
            cp -r "$item" "$DATA_DIR/scene5_high/engine/"
            ;;
        *)
            # Copy fonts, meshes, envmaps, etc.
            cp -r "$item" "$DATA_DIR/scene5_high/engine/"
            ;;
    esac
done

# Copy scene5_high/export with only ETC2 textures
mkdir -p $DATA_DIR/scene5_high/export
for item in /workspace/gfxbench-data50/data/gfx/scene5_high/export/*; do
    basename=$(basename "$item")
    case "$basename" in
        images_ASTC|images_DXT5)
            # Skip non-Android texture formats
            ;;
        images_ETC2)
            # Copy ETC2 textures
            cp -r "$item" "$DATA_DIR/scene5_high/export/"
            ;;
        *)
            # Copy meshes, materials, lights, animations, etc.
            cp -r "$item" "$DATA_DIR/scene5_high/export/"
            ;;
    esac
done

# v5 test data - scene5_normal (no separate textures - shares with scene5_high or uses procedural)
echo "  Copying v5 test data (scene5_normal)..."
mkdir -p $DATA_DIR/scene5_normal
cp -r /workspace/gfxbench-data50/data/gfx/scene5_normal/* $DATA_DIR/scene5_normal/

echo "  Assets preparation complete."
echo "  Total assets size:"
du -sh $ASSETS_DIR/
echo "  Assets breakdown:"
du -sh $ASSETS_DIR/*/

echo "[8/10] Building APK for each architecture..."

build_apk_for_arch() {
    local ARCH=$1
    local NATIVE_DIR=$NATIVE_LIBS_DIR/$ARCH

    if [ ! -d "$NATIVE_DIR" ]; then
        echo "  WARNING: Native lib dir $NATIVE_DIR not found, skipping $ARCH"
        return
    fi

    local APK_NAME=gfxbench-${ARCH}
    local APK_DIR=$OUTPUT_DIR/apk_${ARCH}
    local UNSIGNED_APK=$APK_DIR/${APK_NAME}-unsigned.apk
    local ALIGNED_APK=$APK_DIR/${APK_NAME}-aligned.apk
    local SIGNED_APK=$APK_DIR/${APK_NAME}.apk
    local DIST_DIR=/workspace/gfxbench/dist

    rm -rf $APK_DIR
    mkdir -p $APK_DIR

    echo "  Building $ARCH APK..."

    # Create lib directory with native libs
    mkdir -p $APK_DIR/lib/$ARCH
    cp $NATIVE_DIR/*.so $APK_DIR/lib/$ARCH/

    # Copy resources
    cp -r $RES_EXTRACT_DIR/res $APK_DIR/ 2>/dev/null || true
    cp $RES_EXTRACT_DIR/resources.arsc $APK_DIR/ 2>/dev/null || true
    cp $RES_EXTRACT_DIR/AndroidManifest.xml $APK_DIR/AndroidManifest.xml

    # Copy assets
    cp -r $ASSETS_DIR $APK_DIR/assets

    # Build unsigned APK
    cd $APK_DIR

    $JAVA_HOME/bin/jar cf $UNSIGNED_APK \
        AndroidManifest.xml \
        resources.arsc \
        res \
        lib \
        assets

    cd $OUTPUT_DIR

    # Add DEX files
    for dex_file in $DEX_OUTPUT/*.dex; do
        $JAVA_HOME/bin/jar uf $UNSIGNED_APK -C $DEX_OUTPUT $(basename $dex_file)
    done

    # Align
    $BUILD_TOOLS/zipalign -f 4 $UNSIGNED_APK $ALIGNED_APK

    # Sign
    mkdir -p $DIST_DIR
    $BUILD_TOOLS/apksigner sign \
        --ks $PROJECT_DIR/debug.jks \
        --ks-pass pass:debug1 \
        --key-pass pass:debug1 \
        --ks-key-alias debug1 \
        --out $SIGNED_APK \
        $ALIGNED_APK

    cp $SIGNED_APK $DIST_DIR/${APK_NAME}.apk

    echo "  Built: $DIST_DIR/${APK_NAME}.apk"
    ls -lh $DIST_DIR/${APK_NAME}.apk
}

echo "  Building for armeabi-v7a..."
build_apk_for_arch "armeabi-v7a"

echo "  Building for arm64-v8a..."
build_apk_for_arch "arm64-v8a"

echo ""
echo "[9/10] Verifying APKs..."

DIST_DIR=/workspace/gfxbench/dist
for apk in $DIST_DIR/gfxbench-*.apk; do
    if [ -f "$apk" ]; then
        echo "  Verifying $apk..."
        $BUILD_TOOLS/apksigner verify --verbose "$apk" 2>&1 | head -10
        echo ""
        echo "  APK contents (assets):"
        unzip -l "$apk" | grep "^.*assets/" | head -30
        echo "  ..."
        echo "  Total asset entries: $(unzip -l "$apk" | grep "^.*assets/" | wc -l)"
        echo ""
    fi
done

echo ""
echo "[10/10] Final summary..."
echo ""
echo "Output APKs:"
ls -lh $DIST_DIR/gfxbench-*.apk 2>/dev/null || echo "  No APKs found!"
echo ""
echo "=== Build Complete ==="
