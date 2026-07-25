load("@bazel_lib//lib:run_binary.bzl", "run_binary")

def run_butane(name, src, out = None, **kwargs):
    out = out or ("%s.ign" % name)
    run_binary(
        name = name,
        srcs = [src],
        outs = [out],
        tool = "//tools:butane",
        args = [
            "--strict",
            "--output",
            "$(RULEDIR)/%s" % out,
            "$(execpath %s)" % src,
        ],
        progress_message = "Generating Ignition from Butane config",
        **kwargs
    )

def zstd_compress(name, src, out = None, **kwargs):
    out = out or ("%s.zstd" % name)
    run_binary(
        name = name,
        srcs = [src],
        outs = [out],
        tool = "@zstd//:zstd_cli",
        args = [
            "--quiet",
            "--no-progress",
            "-T0",  # Auto-detect number of threads.
            "-19",  # Compression level (should it be configurable?).
            "-f",
            "$(execpath %s)" % src,
            "-o",
            "$(RULEDIR)/%s" % out,
        ],
        progress_message = "Compressing using zstd",
        **kwargs
    )
