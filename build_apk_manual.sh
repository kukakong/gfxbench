#!/bin/bash
set -e

echo "=== Manual Android APK Build Script ==="

export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export ANDROID_SDK=$HOME/android-sdk
export BUILD_TOOLS=$ANDROID_SDK/build-tools/35.0.0
export PLATFORM=$ANDROID_SDK/platforms/android-35
export ANDROID_JAR=$PLATFORM/android.jar

export PATH=$JAVA_HOME/bin:$BUILD_TOOLS:$PATH

PROJECT_DIR=/workspace/app_android
OUTPUT_DIR=/tmp/apk_build
TFW_PKG=/workspace/tfw-pkg

rm -rf $OUTPUT_DIR
mkdir -p $OUTPUT_DIR

echo "[1/8] Setting up dependencies..."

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

echo "[2/8] Merging resources with Python script..."

python3 /workspace/merge_resources.py

MERGED_RES_DIR=$OUTPUT_DIR/merged_res

echo "  Merged resource directories:"
ls $MERGED_RES_DIR/

echo "[3/8] Compiling and linking resources with aapt2..."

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

echo "[4/8] Collecting and compiling Java sources..."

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

echo "[5/8] Converting class files to DEX..."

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

echo "[6/8] Extracting resources from linked APK..."

RES_EXTRACT_DIR=$OUTPUT_DIR/extracted_res
mkdir -p $RES_EXTRACT_DIR

cd $RES_EXTRACT_DIR
$JAVA_HOME/bin/jar xf $LINKED_RES_APK
cd -

echo "  Extracted resources:"
ls -la $RES_EXTRACT_DIR/

echo "[7/8] Building APK for each architecture..."

build_apk_for_arch() {
    local ARCH=$1
    local NATIVE_LIB_DIR=$TFW_PKG/libs/$ARCH

    if [ ! -d "$NATIVE_LIB_DIR" ]; then
        echo "  WARNING: Native lib dir $NATIVE_LIB_DIR not found, skipping $ARCH"
        return
    fi

    local APK_NAME=gfxbench-${ARCH}
    local APK_DIR=$OUTPUT_DIR/apk_${ARCH}
    local UNSIGNED_APK=$APK_DIR/${APK_NAME}-unsigned.apk
    local ALIGNED_APK=$APK_DIR/${APK_NAME}-aligned.apk
    local SIGNED_APK=$APK_DIR/${APK_NAME}.apk
    local FINAL_APK=$TFW_PKG/${APK_NAME}.apk

    rm -rf $APK_DIR
    mkdir -p $APK_DIR

    echo "  Building $ARCH APK..."

    mkdir -p $APK_DIR/lib/$ARCH
    cp $NATIVE_LIB_DIR/*.so $APK_DIR/lib/$ARCH/

    cp -r $RES_EXTRACT_DIR/res $APK_DIR/ 2>/dev/null || true
    cp $RES_EXTRACT_DIR/resources.arsc $APK_DIR/ 2>/dev/null || true
    cp $RES_EXTRACT_DIR/AndroidManifest.xml $APK_DIR/AndroidManifest.xml

    cd $APK_DIR

    $JAVA_HOME/bin/jar cf $UNSIGNED_APK \
        AndroidManifest.xml \
        resources.arsc \
        res \
        lib

    cd $OUTPUT_DIR

    for dex_file in $DEX_OUTPUT/*.dex; do
        $JAVA_HOME/bin/jar uf $UNSIGNED_APK -C $DEX_OUTPUT $(basename $dex_file)
    done

    $BUILD_TOOLS/zipalign -f 4 $UNSIGNED_APK $ALIGNED_APK

    $BUILD_TOOLS/apksigner sign \
        --ks $PROJECT_DIR/debug.jks \
        --ks-pass pass:debug1 \
        --key-pass pass:debug1 \
        --ks-key-alias debug1 \
        --out $SIGNED_APK \
        $ALIGNED_APK

    cp $SIGNED_APK $FINAL_APK

    echo "  Built: $FINAL_APK"
    ls -la $FINAL_APK
}

echo "  Building for armeabi-v7a..."
build_apk_for_arch "armeabi-v7a"

echo "  Building for arm64-v8a..."
build_apk_for_arch "arm64-v8a"

echo ""
echo "[8/8] Verifying APKs..."

for apk in $TFW_PKG/gfxbench-*.apk; do
    if [ -f "$apk" ]; then
        echo "  Verifying $apk..."
        $BUILD_TOOLS/apksigner verify --verbose "$apk" 2>&1 | head -10
    fi
done

echo ""
echo "=== Build Complete ==="
echo "Output APKs:"
ls -la $TFW_PKG/gfxbench-*.apk 2>/dev/null || echo "  No APKs found!"
