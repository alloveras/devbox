load("@rules_img//img:providers.bzl", "ImageManifestInfo", "ImageIndexInfo")
load("@aspect_bazel_lib//lib:run_binary.bzl", "run_binary")

def _resolve_layers_impl(ctx):
    layer_blobs = []
    if ImageIndexInfo in ctx.attr.image:
        manifests = ctx.attr.image[ImageIndexInfo].manifests
        if manifests:
            info = manifests[0]
            if hasattr(info, "layers"):
                for l in info.layers:
                    if hasattr(l, "blob") and l.blob:
                        layer_blobs.append(l.blob)
                    elif hasattr(l, "uncompressed_blob") and l.uncompressed_blob:
                        layer_blobs.append(l.uncompressed_blob)
    elif ImageManifestInfo in ctx.attr.image:
        info = ctx.attr.image[ImageManifestInfo]
        if hasattr(info, "layers"):
            for l in info.layers:
                if hasattr(l, "blob") and l.blob:
                    layer_blobs.append(l.blob)
                elif hasattr(l, "uncompressed_blob") and l.uncompressed_blob:
                    layer_blobs.append(l.uncompressed_blob)

    if not layer_blobs:
        layer_blobs = ctx.files.image

    return [DefaultInfo(files = depset(layer_blobs))]

resolve_layers = rule(
    implementation = _resolve_layers_impl,
    attrs = {
        "image": attr.label(mandatory = True),
    },
)

def build_baguette_image(name, microos, config_ign, init):
    resolve_layers(
        name = name + "_layers",
        image = microos,
    )

    run_binary(
        name = name,
        tool = "//tools:builder",
        srcs = [name + "_layers", config_ign, init, "//tools:mkfs_btrfs_bin"],
        outs = [name + ".img"],
        args = [
            "$(location :" + name + ".img)",
            "$(location //tools:mkfs_btrfs_bin)",
            "$(location " + config_ign + ")",
            "$(location " + init + ")",
            "$(locations :" + name + "_layers)",
        ],
        progress_message = "Building Baguette BTRFS Image",
    )
