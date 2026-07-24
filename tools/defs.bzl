def _run_butane_impl(ctx):
    out = ctx.actions.declare_file(ctx.label.name + ".ign")

    ctx.actions.run(
        inputs = [ctx.file.src],
        outputs = [out],
        executable = ctx.executable._butane,
        arguments = ["--strict", "--output", out.path, ctx.file.src.path],
        progress_message = "Generating Ignition from Butane config %s" % ctx.file.src.short_path,
    )

    return [DefaultInfo(files = depset([out]))]

run_butane = rule(
    implementation = _run_butane_impl,
    attrs = {
        "src": attr.label(allow_single_file = [".bu"], mandatory = True),
        "_butane": attr.label(
            default = "//tools:butane_bin",
            executable = True,
            cfg = "exec",
        ),
    },
)

def _zstd_compress_impl(ctx):
    out = ctx.actions.declare_file(ctx.label.name + ".zst")

    script = """
    {zstd} -T0 -19 -f -c < {src} > {out}
    """.format(
        zstd = ctx.executable._zstd.path,
        src = ctx.file.src.path,
        out = out.path,
    )

    ctx.actions.run_shell(
        inputs = [ctx.file.src],
        outputs = [out],
        tools = [ctx.executable._zstd],
        command = script,
        progress_message = "Compressing %s" % ctx.file.src.short_path,
    )

    return [DefaultInfo(files = depset([out]))]

zstd_compress = rule(
    implementation = _zstd_compress_impl,
    attrs = {
        "src": attr.label(allow_single_file = True, mandatory = True),
        "_zstd": attr.label(
            default = "@zstd//:zstd_cli",
            executable = True,
            cfg = "exec",
        ),
    },
)
