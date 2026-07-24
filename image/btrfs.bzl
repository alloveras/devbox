load("@rules_img//img:providers.bzl", "ImageManifestInfo", "ImageIndexInfo", "LayersInfo")

def _build_baguette_image_impl(ctx):
    out = ctx.actions.declare_file(ctx.label.name + ".img")

    layer_blobs = []
    if ImageIndexInfo in ctx.attr.microos:
        manifests = ctx.attr.microos[ImageIndexInfo].manifests
        if manifests:
            info = manifests[0]
            if hasattr(info, "layers"):
                for l in info.layers:
                    if hasattr(l, "blob") and l.blob:
                        layer_blobs.append(l.blob)
                    elif hasattr(l, "uncompressed_blob") and l.uncompressed_blob:
                        layer_blobs.append(l.uncompressed_blob)
    elif ImageManifestInfo in ctx.attr.microos:
        info = ctx.attr.microos[ImageManifestInfo]
        if hasattr(info, "layers"):
            for l in info.layers:
                if hasattr(l, "blob") and l.blob:
                    layer_blobs.append(l.blob)
                elif hasattr(l, "uncompressed_blob") and l.uncompressed_blob:
                    layer_blobs.append(l.uncompressed_blob)

    if not layer_blobs:
        layer_blobs = ctx.files.microos

    args = ctx.actions.args()
    args.add(out.path)
    args.add(ctx.executable._mkfs_btrfs.path)
    args.add(ctx.file.config_ign.path)
    args.add(ctx.executable.init.path)
    for layer in layer_blobs:
        args.add(layer.path)

    ctx.actions.run(
        inputs = layer_blobs + [ctx.file.config_ign, ctx.executable.init] + ctx.attr._mkfs_btrfs[DefaultInfo].default_runfiles.files.to_list(),
        outputs = [out],
        executable = ctx.executable._builder,
        arguments = [args],
        progress_message = "Building BTRFS image %s" % out.short_path,
    )

    return [DefaultInfo(files = depset([out]))]

build_baguette_image = rule(
    implementation = _build_baguette_image_impl,
    attrs = {
        "microos": attr.label(mandatory = True),
        "config_ign": attr.label(allow_single_file = True, mandatory = True),
        "init": attr.label(executable = True, cfg = "exec", mandatory = True),
        "_mkfs_btrfs": attr.label(
            default = "//tools:mkfs_btrfs_wrapper",
            executable = True,
            cfg = "exec",
        ),
        "_builder": attr.label(
            default = "//tools:builder",
            executable = True,
            cfg = "exec",
        ),
    },
)
