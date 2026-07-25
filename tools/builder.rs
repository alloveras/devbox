use std::env;
use std::fs::{self, File};
use std::os::unix::process::CommandExt;
use std::process::Command;
use tar::Archive;
use flate2::read::GzDecoder;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = env::args().collect();
    if args.len() < 5 {
        eprintln!("Usage: builder <out_img> <mkfs_btrfs> <config_ign> <init_bin> [<microos_layer1> ...]");
        std::process::exit(1);
    }

    let out_img = &args[1];
    let mkfs_btrfs = &args[2];
    let config_ign = &args[3];
    let init_bin = &args[4];
    let layers = if args.len() > 5 { &args[5..] } else { &[] };

    let f = File::create(out_img)?;
    f.set_len(15 * 1024 * 1024 * 1024)?;

    let tmp_dir = env::temp_dir().join(format!("builder_{}", std::process::id()));
    fs::create_dir_all(&tmp_dir)?;

    let snap_dir = tmp_dir.join("snapshots/1/snapshot");
    fs::create_dir_all(&snap_dir)?;

    fs::create_dir_all(tmp_dir.join("var"))?;
    fs::create_dir_all(tmp_dir.join("home"))?;
    fs::create_dir_all(tmp_dir.join("srv"))?;

    for layer in layers {
        let f = File::open(layer)?;
        if layer.ends_with(".tar.gz") || layer.ends_with(".tgz") || layer.ends_with("blob") {
            let tar = GzDecoder::new(f);
            let mut archive = Archive::new(tar);
            archive.unpack(&snap_dir).ok();
        } else {
            let mut archive = Archive::new(f);
            archive.unpack(&snap_dir).ok();
        }
    }

    fs::create_dir_all(tmp_dir.join("etc/sysconfig"))?;
    fs::write(tmp_dir.join("etc/sysconfig/transactional-update"), "LAST_TRANSACTION_SNAPSHOT=\"1\"\n")?;

    fs::create_dir_all(tmp_dir.join("ignition"))?;
    fs::copy(config_ign, tmp_dir.join("ignition/config.ign"))?;
    fs::copy(init_bin, tmp_dir.join("init"))?;

    let mkfs_path = fs::canonicalize(mkfs_btrfs)?;

    // CommandExt::arg0 sets argv[0] which triggers the busybox applet mkfs.btrfs inside btrfs.box.static
    let status = Command::new(&mkfs_path)
        .arg0("mkfs.btrfs")
        .arg("--quiet")
        .arg("-r")
        .arg(&tmp_dir)
        .arg("--subvol")
        .arg("snapshots/1/snapshot")
        .arg("--subvol")
        .arg("var")
        .arg("--subvol")
        .arg("home")
        .arg("--subvol")
        .arg("srv")
        .arg(out_img)
        .status()?;

    if !status.success() {
        return Err(format!("mkfs.btrfs failed with status: {}", status).into());
    }

    let _ = fs::remove_dir_all(&tmp_dir);

    Ok(())
}
