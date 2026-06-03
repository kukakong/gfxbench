#!/bin/bash
set -e

echo "=== GFXBench APK Rebuild with Assets ==="

export JAVA_HOME=/root/.local/share/mise/installs/java/17.0.2
export ANDROID_SDK=$HOME/android-sdk
export BUILD_TOOLS=$ANDROID_SDK/build-tools/35.0.0
export PATH=$JAVA_HOME/bin:$BUILD_TOOLS:$PATH

PROJECT_DIR=/workspace/app_android
DIST_DIR=/workspace/gfxbench/dist
WORK_DIR=/tmp/apk_rebuild

rm -rf $WORK_DIR
mkdir -p $WORK_DIR

echo "[1/5] Preparing assets directory..."

ASSETS_DIR=$WORK_DIR/assets
mkdir -p $ASSETS_DIR

# --- Test list JSONs ---
echo "  Copying testlist JSONs..."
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

echo "    Testlist files: $(ls $ASSETS_DIR/testlist*.json 2>/dev/null | wc -l)"

# --- Config JSONs ---
echo "  Copying config JSONs..."
mkdir -p $ASSETS_DIR/config

# v4 GL configs
cp /workspace/gfxbench40/resources/gfxbench_gl/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 GL configs
cp /workspace/gfxbench50/resources/gfxbench_gl/4.1/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/5.0/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/5.1/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

# v5 Vulkan configs
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.0/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.1/config/*.json $ASSETS_DIR/config/ 2>/dev/null || true

echo "    Config files: $(ls $ASSETS_DIR/config/*.json 2>/dev/null | wc -l)"

# --- Localization strings ---
echo "  Copying localization files..."
mkdir -p $ASSETS_DIR/localization
cp /workspace/frameworks/localization/translated/*.xml $ASSETS_DIR/localization/

echo "    Localization files: $(ls $ASSETS_DIR/localization/*.xml 2>/dev/null | wc -l)"

# --- Result detail viewer ---
echo "  Copying resultdetail files..."
mkdir -p $ASSETS_DIR/resultdetail
cp /workspace/frameworks/testfw/resultdetail/* $ASSETS_DIR/resultdetail/

echo "    Resultdetail files: $(ls $ASSETS_DIR/resultdetail/ 2>/dev/null | wc -l)"

# --- Test images ---
echo "  Copying test images..."
mkdir -p $ASSETS_DIR/images

# v4 GL images
cp /workspace/gfxbench40/resources/gfxbench_gl/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 GL images
cp /workspace/gfxbench50/resources/gfxbench_gl/4.1/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/5.0/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_gl/5.1/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

# v5 Vulkan images
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.0/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true
cp /workspace/gfxbench50/resources/gfxbench_vulkan/5.1/images/*.png $ASSETS_DIR/images/ 2>/dev/null || true

echo "    Image files: $(ls $ASSETS_DIR/images/*.png 2>/dev/null | wc -l)"

# --- Benchmark test data ---
echo "  Copying benchmark test data (ETC2/ETC1 textures only)..."

DATA_DIR=$ASSETS_DIR/data/gfx
mkdir -p $DATA_DIR

# Function to copy test data with only ETC2/ETC1 textures
copy_test_data_v4() {
    local SRC_DIR=$1
    local TEST_NAME=$(basename "$SRC_DIR")
    local DST_DIR=$DATA_DIR/$TEST_NAME

    echo "    Processing $TEST_NAME..."
    mkdir -p $DST_DIR

    # Copy all non-image files and directories first
    for item in "$SRC_DIR"/*; do
        local bname=$(basename "$item")
        case "$bname" in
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
    copy_test_data_v4 "$test_dir"
done

# v5 test data - scene5_high
echo "  Copying v5 test data (scene5_high)..."
mkdir -p $DATA_DIR/scene5_high

# Copy scene5_high top-level files
for item in /workspace/gfxbench-data50/data/gfx/scene5_high/*; do
    bname=$(basename "$item")
    case "$bname" in
        engine|export|editor)
            # Handle these specially below
            ;;
        *)
            cp -r "$item" "$DATA_DIR/scene5_high/"
            ;;
    esac
done

# Copy scene5_high/editor
cp -r /workspace/gfxbench-data50/data/gfx/scene5_high/editor $DATA_DIR/scene5_high/

# Copy scene5_high/engine with only ETC2 textures
mkdir -p $DATA_DIR/scene5_high/engine
for item in /workspace/gfxbench-data50/data/gfx/scene5_high/engine/*; do
    bname=$(basename "$item")
    case "$bname" in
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
    bname=$(basename "$item")
    case "$bname" in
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

# v5 test data - scene5_normal
echo "  Copying v5 test data (scene5_normal)..."
mkdir -p $DATA_DIR/scene5_normal
cp -r /workspace/gfxbench-data50/data/gfx/scene5_normal/* $DATA_DIR/scene5_normal/

echo "  Assets preparation complete."
echo "  Total assets size:"
du -sh $ASSETS_DIR/
echo "  Assets breakdown:"
du -sh $ASSETS_DIR/*/

echo ""
echo "[2/5] Extracting existing APKs..."

for ARCH in armeabi-v7a arm64-v8a; do
    EXTRACT_DIR=$WORK_DIR/extract_${ARCH}
    mkdir -p $EXTRACT_DIR
    
    if [ -f "$DIST_DIR/gfxbench-${ARCH}.apk" ]; then
        cd $EXTRACT_DIR
        unzip -o "$DIST_DIR/gfxbench-${ARCH}.apk"
        cd $WORK_DIR
        echo "  Extracted $ARCH APK"
    else
        echo "  WARNING: $DIST_DIR/gfxbench-${ARCH}.apk not found!"
    fi
done

echo ""
echo "[3/5] Adding assets to APKs..."

for ARCH in armeabi-v7a arm64-v8a; do
    EXTRACT_DIR=$WORK_DIR/extract_${ARCH}
    
    if [ ! -d "$EXTRACT_DIR" ]; then
        echo "  Skipping $ARCH - not extracted"
        continue
    fi
    
    # Copy assets into the extracted APK directory
    cp -r $ASSETS_DIR $EXTRACT_DIR/assets
    
    echo "  Added assets to $ARCH"
done

echo ""
echo "[4/5] Rebuilding and signing APKs..."

mkdir -p $DIST_DIR

for ARCH in armeabi-v7a arm64-v8a; do
    EXTRACT_DIR=$WORK_DIR/extract_${ARCH}
    
    if [ ! -d "$EXTRACT_DIR" ]; then
        echo "  Skipping $ARCH - not extracted"
        continue
    fi
    
    UNSIGNED_APK=$WORK_DIR/gfxbench-${ARCH}-unsigned.apk
    ALIGNED_APK=$WORK_DIR/gfxbench-${ARCH}-aligned.apk
    SIGNED_APK=$DIST_DIR/gfxbench-${ARCH}.apk
    
    echo "  Packaging $ARCH APK..."
    
    # Create the APK from the extracted directory
    cd $EXTRACT_DIR
    $JAVA_HOME/bin/jar cf $UNSIGNED_APK \
        AndroidManifest.xml \
        resources.arsc \
        res \
        lib \
        assets \
        classes.dex
    cd $WORK_DIR
    
    # Align
    $BUILD_TOOLS/zipalign -f 4 $UNSIGNED_APK $ALIGNED_APK
    
    # Sign
    $BUILD_TOOLS/apksigner sign \
        --ks $PROJECT_DIR/debug.jks \
        --ks-pass pass:debug1 \
        --key-pass pass:debug1 \
        --ks-key-alias debug1 \
        --out $SIGNED_APK \
        $ALIGNED_APK
    
    echo "  Built: $SIGNED_APK"
done

echo ""
echo "[5/5] Verifying APKs..."

for apk in $DIST_DIR/gfxbench-*.apk; do
    if [ -f "$apk" ]; then
        echo ""
        echo "  Verifying $apk..."
        $BUILD_TOOLS/apksigner verify --verbose "$apk" 2>&1 | head -10
        
        echo ""
        echo "  APK size: $(ls -lh "$apk" | awk '{print $5}')"
        
        echo ""
        echo "  Assets in APK:"
        unzip -l "$apk" | grep "assets/" | head -30
        echo "  ..."
        
        ASSET_COUNT=$(unzip -l "$apk" | grep "assets/" | wc -l)
        echo "  Total asset entries: $ASSET_COUNT"
        
        # Check key asset categories
        echo ""
        echo "  Key asset checks:"
        unzip -l "$apk" | grep "assets/testlist" | head -5
        unzip -l "$apk" | grep "assets/config/" | head -5
        unzip -l "$apk" | grep "assets/localization/" | head -3
        unzip -l "$apk" | grep "assets/resultdetail/" | head -3
        unzip -l "$apk" | grep "assets/data/gfx/" | head -5
    fi
done

echo ""
echo "=== Build Complete ==="
echo "Output APKs:"
ls -lh $DIST_DIR/gfxbench-*.apk 2>/dev/null || echo "  No APKs found!"
