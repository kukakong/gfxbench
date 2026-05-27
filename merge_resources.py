#!/usr/bin/env python3
import os
import shutil
import xml.etree.ElementTree as ET

OUTPUT_DIR = "/tmp/apk_build/merged_res"

RES_DIRS = [
    "/workspace/app_android/benchui-lib/src/main/res",
    "/workspace/app_android/customcomponents/src/main/res",
    "/workspace/app_android/app-template/gfxbench/res",
    "/workspace/frameworks/testfw/android/testfw-lib/src/main/res",
]

VALUES_DIRS = {"values", "values-hdpi", "values-ldpi", "values-mdpi", "values-sw600dp",
               "values-sw720dp-land", "values-v11", "values-v14", "values-xhdpi",
               "values-xlarge", "values-xxhdpi", "values-hu", "values-ja", "values-zh"}

def is_values_dir(dir_name):
    return dir_name in VALUES_DIRS or dir_name.startswith("values-")

def merge_xml_values(src_file, dest_file):
    if not os.path.exists(dest_file):
        shutil.copy2(src_file, dest_file)
        return

    try:
        src_tree = ET.parse(src_file)
        dest_tree = ET.parse(dest_file)
        src_root = src_tree.getroot()
        dest_root = dest_tree.getroot()

        src_tags = set()
        for child in src_root:
            tag = child.tag
            name = child.get("name", "")
            key = (tag, name)
            src_tags.add(key)

        for child in list(dest_root):
            tag = child.tag
            name = child.get("name", "")
            key = (tag, name)
            if key in src_tags:
                dest_root.remove(child)

        for child in src_root:
            dest_root.append(child)

        ET.indent(dest_tree, space="    ")
        dest_tree.write(dest_file, encoding="unicode", xml_declaration=True)
    except ET.ParseError:
        shutil.copy2(src_file, dest_file)

def merge_file_into(src_file, dest_file):
    if not os.path.exists(src_file) or not os.path.exists(dest_file):
        return
    merge_xml_values(src_file, dest_file)

def consolidate_value_files(values_dir):
    strings_xml = os.path.join(values_dir, "strings.xml")
    app_template_xml = os.path.join(values_dir, "app_template.xml")
    if os.path.exists(app_template_xml) and os.path.exists(strings_xml):
        merge_file_into(app_template_xml, strings_xml)
        os.remove(app_template_xml)
        print(f"  Consolidated app_template.xml into strings.xml")

def process_template_files():
    values_dir = os.path.join(OUTPUT_DIR, "values")
    os.makedirs(values_dir, exist_ok=True)

    template_dir = "/workspace/app_android/app-template"

    colors_blue = os.path.join(template_dir, "res.values.colors_blue.xml")
    colors_dest = os.path.join(values_dir, "colors.xml")
    if os.path.exists(colors_blue) and os.path.exists(colors_dest):
        merge_file_into(colors_blue, colors_dest)
        print(f"  Merged colors_blue.xml overrides into colors.xml")

    gfxbench_in = os.path.join(template_dir, "res.values.gfxbench.xml.in")
    if os.path.exists(gfxbench_in):
        content = open(gfxbench_in).read()
        content = content.replace("@PRODUCT_NAME@", "GFXBench 5.0 Corporate")
        content = content.replace("@PRODUCT_VERSION@", "5.0.0")
        content = content.replace("@PRODUCT_ID@", "v500000_corporate")
        content = content.replace("@STORE_NAME@", "Google Play")
        content = content.replace("@KII_DISTRIBUTION_ID@", "")

        gfxbench_file = os.path.join(values_dir, "_gfxbench_tmp.xml")
        with open(gfxbench_file, "w") as f:
            f.write(content)

        strings_xml = os.path.join(values_dir, "strings.xml")
        if os.path.exists(strings_xml):
            merge_file_into(gfxbench_file, strings_xml)
            print(f"  Merged gfxbench overrides into strings.xml")

        os.remove(gfxbench_file)

    consolidate_value_files(values_dir)

def merge_resources():
    if os.path.exists(OUTPUT_DIR):
        shutil.rmtree(OUTPUT_DIR)
    os.makedirs(OUTPUT_DIR, exist_ok=True)

    for res_dir in RES_DIRS:
        if not os.path.isdir(res_dir):
            print(f"  Skipping missing: {res_dir}")
            continue
        print(f"  Merging: {res_dir}")
        for root, dirs, files in os.walk(res_dir):
            rel_dir = os.path.relpath(root, res_dir)
            dest_dir = os.path.join(OUTPUT_DIR, rel_dir)
            os.makedirs(dest_dir, exist_ok=True)
            for f in files:
                src_file = os.path.join(root, f)
                dest_file = os.path.join(dest_dir, f)
                if os.path.exists(dest_file):
                    dir_name = os.path.basename(os.path.dirname(src_file))
                    if is_values_dir(dir_name) and f.endswith(".xml"):
                        merge_xml_values(src_file, dest_file)
                    else:
                        shutil.copy2(src_file, dest_file)
                else:
                    shutil.copy2(src_file, dest_file)

    process_template_files()
    print(f"  Merged resources written to {OUTPUT_DIR}")

if __name__ == "__main__":
    merge_resources()
