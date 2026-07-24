use std::fs;
use std::io::{Read, Write};
use std::os::unix::process::CommandExt;
use std::process::{Command, exit};
use std::path::Path;

use nix::mount::{mount, MsFlags};
use nix::unistd::pivot_root;

fn main() {
    println!("Starting Baguette Pre-Init...");

    fs::create_dir_all("/proc").ok();
    fs::create_dir_all("/sys").ok();
    fs::create_dir_all("/dev").ok();

    let none: Option<&str> = None;
    mount(Some("proc"), "/proc", Some("proc"), MsFlags::empty(), none).unwrap();
    mount(Some("sysfs"), "/sys", Some("sysfs"), MsFlags::empty(), none).unwrap();
    mount(Some("devtmpfs"), "/dev", Some("devtmpfs"), MsFlags::empty(), none).unwrap();

    let root_dev = if Path::new("/dev/vdb").exists() { "/dev/vdb" } else { "/dev/vda" };

    let state_mnt = "/tmp/state_mnt";
    fs::create_dir_all(state_mnt).unwrap();

    if mount(Some(root_dev), state_mnt, Some("btrfs"), MsFlags::empty(), Some("subvolid=5")).is_err() {
        println!("Failed to mount top-level BTRFS volume on {}", root_dev);
        exit(1);
    }

    let boot_lock = format!("{}/boot_attempt.lock", state_mnt);
    let mut boot_count = 0;
    if let Ok(mut file) = fs::File::open(&boot_lock) {
        let mut s = String::new();
        file.read_to_string(&mut s).ok();
        boot_count = s.trim().parse::<u8>().unwrap_or(0);
    }

    let tu_config_path = format!("{}/etc/sysconfig/transactional-update", state_mnt);

    if boot_count >= 2 {
        println!("Boot failed twice! Rolling back...");
        let fallback = format!("{}/last_working_snapshot.txt", state_mnt);
        if let Ok(mut file) = fs::File::open(&fallback) {
            let mut s = String::new();
            file.read_to_string(&mut s).ok();
            let last_working = s.trim();
            if !last_working.is_empty() {
                let new_config = format!("LAST_TRANSACTION_SNAPSHOT=\"{}\"\n", last_working);
                if let Ok(mut f) = fs::File::create(&tu_config_path) {
                    f.write_all(new_config.as_bytes()).ok();
                }
            }
        }
        let _ = fs::remove_file(&boot_lock);
    } else {
        if let Ok(mut file) = fs::File::create(&boot_lock) {
            file.write_all((boot_count + 1).to_string().as_bytes()).ok();
        }
    }

    let mut snapshot_id = "1".to_string(); // fallback
    if let Ok(mut file) = fs::File::open(&tu_config_path) {
        let mut s = String::new();
        file.read_to_string(&mut s).ok();
        for line in s.lines() {
            if line.starts_with("LAST_TRANSACTION_SNAPSHOT=") {
                snapshot_id = line.trim_start_matches("LAST_TRANSACTION_SNAPSHOT=").trim_matches('"').to_string();
            }
        }
    }

    let newroot = "/newroot";
    fs::create_dir_all(newroot).unwrap();

    let snapshot_subvol = format!("snapshots/{}/snapshot", snapshot_id);
    println!("Mounting snapshot subvolume: {} to {}", snapshot_subvol, newroot);

    let options = format!("ro,subvol={}", snapshot_subvol);
    if mount(Some(root_dev), newroot, Some("btrfs"), MsFlags::empty(), Some(options.as_str())).is_err() {
        println!("Failed to mount active snapshot!");
        exit(1);
    }

    let _ = Command::new("umount").arg(state_mnt).status();

    let dev_new = format!("{}/dev", newroot);
    let proc_new = format!("{}/proc", newroot);
    let sys_new = format!("{}/sys", newroot);
    let _ = mount(Some("/dev"), dev_new.as_str(), none, MsFlags::MS_MOVE, none);
    let _ = mount(Some("/proc"), proc_new.as_str(), none, MsFlags::MS_MOVE, none);
    let _ = mount(Some("/sys"), sys_new.as_str(), none, MsFlags::MS_MOVE, none);

    println!("Executing pivot_root...");

    let put_old = format!("{}/oldroot", newroot);
    fs::create_dir_all(&put_old).ok();

    if let Err(e) = pivot_root(newroot, put_old.as_str()) {
        println!("pivot_root failed: {:?}", e);
        exit(1);
    }

    let _ = Command::new("umount").args(&["-l", "/oldroot"]).status();

    let err = Command::new("/usr/lib/systemd/systemd").exec();
    println!("Failed to execute systemd: {:?}", err);
    exit(1);
}
