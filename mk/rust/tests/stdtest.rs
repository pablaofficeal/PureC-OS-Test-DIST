//! Проверка std на PureC OS. Каждый тест отдельно, упал один — остальные всё равно бегут.
//! Без аргументов гоняет всё, `stdtest имя` один тест, `stdtest overflow` роняет стек нарочно.

use std::cell::RefCell;
use std::collections::HashMap;
use std::fs::{self, File, OpenOptions};
use std::io::{self, BufRead, BufReader, Read, Seek, SeekFrom, Write};
use std::net::{TcpListener, TcpStream, UdpSocket};
use std::os::unix::fs::{MetadataExt, PermissionsExt};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Barrier, Condvar, Mutex, Once, RwLock, mpsc};
use std::time::{Duration, Instant, SystemTime};
use std::{env, panic, thread};

type Outcome = Result<(), Box<dyn std::error::Error>>;

fn scratch(name: &str) -> PathBuf {
    env::temp_dir().join(format!("stdtest-{}-{name}", std::process::id()))
}

fn collections() -> Outcome {
    let mut map = HashMap::new();
    for i in 0..10_000u64 {
        map.insert(i, format!("{:.3}", (i as f64).sqrt()));
    }
    assert_eq!(map[&144], "12.000");
    let mut words: Vec<_> = "привет PureC OS из Rust".split(' ').collect();
    words.sort();
    assert_eq!(words.len(), 5);
    assert_eq!("ЗАЁБЫШ".to_lowercase(), "заёбыш");
    Ok(())
}

fn float_math() -> Outcome {
    assert!((std::f64::consts::PI.sin()).abs() < 1e-12);
    assert!((2f64.powf(0.5) - std::f64::consts::SQRT_2).abs() < 1e-15);
    assert_eq!("0.1".parse::<f64>()?.to_string(), "0.1");
    Ok(())
}

fn files() -> Outcome {
    let path = scratch("file");
    let mut file = OpenOptions::new().create(true).truncate(true).read(true).write(true).open(&path)?;
    file.write_all("строка раз\nстрока два\n".as_bytes())?;
    file.sync_all()?;
    file.seek(SeekFrom::Start(0))?;
    let lines: Vec<_> = BufReader::new(&file).lines().collect::<Result<_, _>>()?;
    assert_eq!(lines, ["строка раз", "строка два"]);
    file.set_len(4)?;
    let meta = fs::metadata(&path)?;
    assert_eq!(meta.len(), 4);
    assert!(meta.is_file());
    assert!(meta.ino() != 0, "inode 0");
    let age = SystemTime::now().duration_since(meta.modified()?).unwrap_or_default();
    assert!(age < Duration::from_secs(60), "mtime врёт на {age:?}");
    fs::set_permissions(&path, fs::Permissions::from_mode(0o600))?;
    assert_eq!(fs::metadata(&path)?.mode() & 0o777, 0o600);
    let moved = scratch("moved");
    fs::rename(&path, &moved)?;
    assert_eq!(fs::metadata(&path).unwrap_err().kind(), io::ErrorKind::NotFound);
    fs::remove_file(&moved)?;
    Ok(())
}

fn directories() -> Outcome {
    let root = scratch("dir");
    fs::create_dir_all(root.join("a/b/c"))?;
    fs::write(root.join("a/one"), "1")?;
    fs::write(root.join("a/two"), "22")?;
    std::os::unix::fs::symlink("one", root.join("a/link"))?;
    assert_eq!(fs::read_link(root.join("a/link"))?.to_str(), Some("one"));
    assert_eq!(fs::copy(root.join("a/two"), root.join("a/copy"))?, 2);
    let mut names: Vec<_> =
        fs::read_dir(root.join("a"))?.map(|e| e.map(|e| e.file_name().into_string().unwrap())).collect::<Result<_, _>>()?;
    names.sort();
    assert_eq!(names, ["b", "copy", "link", "one", "two"]);
    assert!(fs::create_dir(root.join("a")).unwrap_err().kind() == io::ErrorKind::AlreadyExists);
    fs::remove_dir_all(&root)?;
    assert!(!root.exists());
    Ok(())
}

fn threads() -> Outcome {
    let total = Arc::new(Mutex::new(0u64));
    let workers: Vec<_> = (0..8u64)
        .map(|id| {
            let total = Arc::clone(&total);
            thread::Builder::new().name(format!("worker-{id}")).spawn(move || {
                for _ in 0..10_000 {
                    *total.lock().unwrap() += 1;
                }
                id
            })
        })
        .collect::<Result<_, _>>()?;
    let ids: u64 = workers.into_iter().map(|w| w.join().unwrap()).sum();
    assert_eq!((ids, *total.lock().unwrap()), (28, 80_000));
    let cpus = thread::available_parallelism()?;
    println!("    cpus: {cpus}");
    Ok(())
}

fn sync_primitives() -> Outcome {
    let (tx, rx) = mpsc::channel();
    for i in 0..4u32 {
        let tx = tx.clone();
        thread::spawn(move || (0..1000).for_each(|n| tx.send(i * n).unwrap()));
    }
    drop(tx);
    assert_eq!(rx.iter().map(u64::from).sum::<u64>(), 6 * 499_500);

    let pair = Arc::new((Mutex::new(false), Condvar::new()));
    let other = Arc::clone(&pair);
    let waker = thread::spawn(move || {
        *other.0.lock().unwrap() = true;
        other.1.notify_one();
    });
    let guard = pair.1.wait_while(pair.0.lock().unwrap(), |ready| !*ready).unwrap();
    drop(guard);
    waker.join().unwrap();

    let start = Instant::now();
    let (_guard, wait) = pair.1.wait_timeout_while(pair.0.lock().unwrap(), Duration::from_millis(50), |_| true).unwrap();
    assert!(wait.timed_out() && start.elapsed() >= Duration::from_millis(50));

    let lock = RwLock::new(5);
    thread::scope(|s| {
        for _ in 0..4 {
            s.spawn(|| assert_eq!(*lock.read().unwrap(), 5));
        }
    });
    *lock.write().unwrap() += 1;
    assert_eq!(*lock.read().unwrap(), 6);

    static ONCE: Once = Once::new();
    static HITS: AtomicUsize = AtomicUsize::new(0);
    let barrier = Barrier::new(4);
    thread::scope(|s| {
        for _ in 0..4 {
            s.spawn(|| {
                barrier.wait();
                ONCE.call_once(|| {
                    HITS.fetch_add(1, Ordering::SeqCst);
                });
            });
        }
    });
    assert_eq!(HITS.load(Ordering::SeqCst), 1);
    Ok(())
}

fn tls_destructors() -> Outcome {
    static DROPS: AtomicUsize = AtomicUsize::new(0);
    struct Noisy;
    impl Drop for Noisy {
        fn drop(&mut self) {
            DROPS.fetch_add(1, Ordering::SeqCst);
        }
    }
    thread_local!(static SLOT: RefCell<Option<Noisy>> = const { RefCell::new(None) });
    for _ in 0..5 {
        thread::spawn(|| SLOT.with(|s| *s.borrow_mut() = Some(Noisy))).join().unwrap();
    }
    assert_eq!(DROPS.load(Ordering::SeqCst), 5);
    Ok(())
}

fn unwinding() -> Outcome {
    struct Flag<'a>(&'a AtomicUsize);
    impl Drop for Flag<'_> {
        fn drop(&mut self) {
            self.0.fetch_add(1, Ordering::SeqCst);
        }
    }
    let drops = AtomicUsize::new(0);
    let hook = panic::take_hook();
    panic::set_hook(Box::new(|_| {}));
    let caught = panic::catch_unwind(panic::AssertUnwindSafe(|| {
        let _flag = Flag(&drops);
        panic!("нарочно");
    }));
    let joined = thread::spawn(|| panic!("в потоке")).join();
    panic::set_hook(hook);
    assert_eq!(caught.unwrap_err().downcast_ref::<&str>(), Some(&"нарочно"));
    assert!(joined.is_err());
    assert_eq!(drops.load(Ordering::SeqCst), 1);
    Ok(())
}

fn backtrace() -> Outcome {
    let text = std::backtrace::Backtrace::force_capture().to_string();
    assert!(text.contains("stdtest::backtrace"), "нет своего имени в трассе:\n{text}");
    Ok(())
}

fn processes() -> Outcome {
    let out = Command::new("echo").arg("из процесса").output()?;
    assert!(out.status.success());
    assert_eq!(String::from_utf8(out.stdout)?.trim(), "из процесса");
    assert_eq!(Command::new("false").status()?.code(), Some(1));

    let mut child = Command::new("cat").stdin(Stdio::piped()).stdout(Stdio::piped()).spawn()?;
    child.stdin.take().unwrap().write_all(b"pipe")?;
    let mut text = String::new();
    child.stdout.take().unwrap().read_to_string(&mut text)?;
    assert!(child.wait()?.success());
    assert_eq!(text, "pipe");

    let me = env::current_exe()?;
    let out = Command::new(&me).arg("print-env").env("STDTEST", "42").current_dir("/").output()?;
    assert_eq!(String::from_utf8(out.stdout)?.trim(), "42 /");
    assert_eq!(Command::new("нет-такой-команды").spawn().unwrap_err().kind(), io::ErrorKind::NotFound);
    Ok(())
}

fn unix_sockets() -> Outcome {
    let (mut a, mut b) = UnixStream::pair()?;
    let echo = thread::spawn(move || -> io::Result<()> {
        let mut buf = [0; 4];
        b.read_exact(&mut buf)?;
        b.write_all(&buf)
    });
    a.write_all(b"ping")?;
    let mut buf = [0; 4];
    a.read_exact(&mut buf)?;
    echo.join().unwrap()?;
    assert_eq!(&buf, b"ping");
    Ok(())
}

fn tcp_loopback() -> Outcome {
    let listener = TcpListener::bind("127.0.0.1:0")?;
    let addr = listener.local_addr()?;
    assert_ne!(addr.port(), 0);
    let server = thread::spawn(move || -> io::Result<()> {
        let (mut peer, _) = listener.accept()?;
        let mut buf = [0; 5];
        peer.read_exact(&mut buf)?;
        peer.write_all(&buf)
    });
    let mut client = TcpStream::connect(addr)?;
    client.set_read_timeout(Some(Duration::from_secs(5)))?;
    client.write_all(b"purec")?;
    let mut buf = [0; 5];
    client.read_exact(&mut buf)?;
    server.join().unwrap()?;
    assert_eq!(&buf, b"purec");
    Ok(())
}

fn udp_loopback() -> Outcome {
    let a = UdpSocket::bind("127.0.0.1:0")?;
    let b = UdpSocket::bind("127.0.0.1:0")?;
    b.set_read_timeout(Some(Duration::from_secs(5)))?;
    a.send_to(b"datagram", b.local_addr()?)?;
    let mut buf = [0; 64];
    let (len, from) = b.recv_from(&mut buf)?;
    assert_eq!(&buf[..len], b"datagram");
    assert_eq!(from.port(), a.local_addr()?.port());
    Ok(())
}

fn time() -> Outcome {
    let start = Instant::now();
    thread::sleep(Duration::from_millis(100));
    let took = start.elapsed();
    assert!(took >= Duration::from_millis(100) && took < Duration::from_secs(2), "{took:?}");
    let unix = SystemTime::now().duration_since(SystemTime::UNIX_EPOCH)?.as_secs();
    assert!(unix > 1_760_000_000, "часы стоят в прошлом: {unix}");
    Ok(())
}

fn big_allocations() -> Outcome {
    let mut block = vec![0u8; 64 << 20];
    block.iter_mut().step_by(4096).for_each(|b| *b = 7);
    block.resize(96 << 20, 1);
    assert_eq!((block[0], block[(96 << 20) - 1]), (7, 1));
    #[repr(align(4096))]
    struct Page([u8; 4096]);
    let page = Box::new(Page([1; 4096]));
    assert_eq!(&raw const *page as usize % 4096, 0);
    assert_eq!(page.0[4095], 1);
    Ok(())
}

fn file_locks() -> Outcome {
    let path = scratch("lock");
    let first = File::create(&path)?;
    first.lock()?;
    let second = File::open(&path)?;
    assert!(second.try_lock().is_err());
    first.unlock()?;
    second.try_lock()?;
    fs::remove_file(&path)?;
    Ok(())
}

fn smash_stack(depth: usize) -> usize {
    let pad = std::hint::black_box([depth; 512]);
    if depth == usize::MAX { 0 } else { smash_stack(depth + 1) + pad[7] }
}

fn main() {
    let tests: &[(&str, fn() -> Outcome)] = &[
        ("collections", collections),
        ("float_math", float_math),
        ("files", files),
        ("directories", directories),
        ("file_locks", file_locks),
        ("threads", threads),
        ("sync", sync_primitives),
        ("tls", tls_destructors),
        ("unwinding", unwinding),
        ("backtrace", backtrace),
        ("processes", processes),
        ("unix_sockets", unix_sockets),
        ("tcp", tcp_loopback),
        ("udp", udp_loopback),
        ("time", time),
        ("alloc", big_allocations),
    ];
    let only = env::args().nth(1);
    match only.as_deref() {
        Some("print-env") => {
            println!("{} {}", env::var("STDTEST").unwrap_or_default(), env::current_dir().unwrap().display());
            return;
        }
        Some("overflow") => {
            println!("{}", smash_stack(0));
            return;
        }
        _ => {}
    }
    println!("std on {} {}", env::consts::OS, env::consts::ARCH);
    let (mut run, mut failed) = (0, 0);
    for (name, test) in tests {
        if only.as_deref().is_some_and(|o| o != *name) {
            continue;
        }
        run += 1;
        match panic::catch_unwind(test) {
            Ok(Ok(())) => println!("PASS {name}"),
            Ok(Err(e)) => {
                failed += 1;
                println!("FAIL {name}: {e}");
            }
            Err(_) => {
                failed += 1;
                println!("FAIL {name}: panic");
            }
        }
    }
    println!("{}/{run} passed", run - failed);
    std::process::exit((failed != 0) as i32);
}
