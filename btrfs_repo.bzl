def _btrfs_static_impl(ctx):
    out = "btrfs.box.static"
    ctx.download(
        url = ctx.attr.url,
        output = out,
        executable = True,
    )

    ctx.symlink(out, "mkfs.btrfs")

    ctx.file("BUILD.bazel", """
filegroup(
    name = "mkfs",
    srcs = ["mkfs.btrfs", "btrfs.box.static"],
    visibility = ["//visibility:public"],
)
""")

btrfs_static_repo = repository_rule(
    implementation = _btrfs_static_impl,
    attrs = {
        "url": attr.string(mandatory = True),
    },
)
