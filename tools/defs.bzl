load("@aspect_bazel_lib//lib:run_binary.bzl", "run_binary")

def butane_transpile(name, src, visibility=None):
    run_binary(
        name = name,
        srcs = [src],
        outs = [name + ".ign"],
        tool = "//tools:butane_bin",
        args = ["--strict", "--output", "$(location " + name + ".ign)", "$(location " + src + ")"],
        progress_message = "Generating Ignition from Butane config",
        visibility = visibility,
    )

def zstd_compress(name, src, visibility=None):
    # zstd has `-o` flag to specify output file without stdout redirection!
    run_binary(
        name = name,
        srcs = [src],
        outs = [name + ".zst"],
        tool = "@zstd//:zstd_cli",
        args = ["-T0", "-19", "-f", "$(location " + src + ")", "-o", "$(location " + name + ".zst)"],
        progress_message = "Compressing using zstd",
        visibility = visibility,
    )
