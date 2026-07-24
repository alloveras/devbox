load("@rules_img//img:providers.bzl", "ImageManifestInfo", "ImageIndexInfo", "LayersInfo")

def _build_baguette_image_impl(ctx):
    out = ctx.actions.declare_file(ctx.label.name + ".img")
    mkfs_bin = ctx.executable._mkfs_btrfs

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

    script = """
    set -e
    truncate -s 15G {out}

    TMPDIR=$(mktemp -d)

    for layer in {microos_layers}; do
        if [ -f "$layer" ]; then
            if tar -tf "$layer" >/dev/null 2>&1; then
                tar -xf "$layer" -C $TMPDIR || true
            fi
        elif [ -d "$layer" ]; then
            for blob in $layer/blobs/sha256/*; do
                if tar -tzf "$blob" >/dev/null 2>&1; then
                    tar -xzf "$blob" -C $TMPDIR || true
                elif tar -tf "$blob" >/dev/null 2>&1; then
                    tar -xf "$blob" -C $TMPDIR || true
                fi
            done
        fi
    done

    mkdir -p $TMPDIR/etc/sysconfig
    echo 'LAST_TRANSACTION_SNAPSHOT="1"' > $TMPDIR/etc/sysconfig/transactional-update

    mkdir -p $TMPDIR/ignition
    cp {config_ign} $TMPDIR/ignition/config.ign
    cp {init_bin} $TMPDIR/init

    export PATH="/bin:/usr/bin:$PATH"

    mkdir -p $TMPDIR/snapshots/1/snapshot $TMPDIR/var $TMPDIR/home $TMPDIR/srv
    {mkfs} -r $TMPDIR --subvol snapshots/1/snapshot --subvol var --subvol home --subvol srv {out}

    chmod -R u+w $TMPDIR
    rm -rf $TMPDIR
    """.format(
        out = out.path,
        mkfs = mkfs_bin.path,
        config_ign = ctx.file.config_ign.path,
        init_bin = ctx.executable.init.path,
        microos_layers = " ".join([l.path for l in layer_blobs]),
    )

    ctx.actions.run_shell(
        inputs = layer_blobs + [ctx.file.config_ign, ctx.executable.init] + ctx.attr._mkfs_btrfs[DefaultInfo].default_runfiles.files.to_list(),
        outputs = [out],
        tools = [mkfs_bin],
        command = script,
        use_default_shell_env = True,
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
    },
)
