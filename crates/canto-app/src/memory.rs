//! Gives memory back. Pictures are opened and dropped by several threads, and the allocator of Linux keeps what
//! each of them once needed: after some hours of browsing that was more than everything Canto really used.

use std::time::Duration;

/// `struct mallinfo2` of glibc
#[repr(C)]
#[derive(Default)]
struct Info {
    arena: usize,
    ordblks: usize,
    smblks: usize,
    hblks: usize,
    hblkhd: usize,
    usmblks: usize,
    fsmblks: usize,
    uordblks: usize,
    fordblks: usize,
    keepcost: usize,
}

extern "C" {
    fn mallopt(param: i32, value: i32) -> i32;
    fn mallinfo2() -> Info;
    fn malloc_trim(pad: usize) -> i32;
}

const M_ARENA_MAX: i32 = -8;
/// Looking is cheap, giving back is not quite, so only when it is worth it
const WORTH_IT: usize = 48 << 20;

fn look() -> Info {
    // SAFETY: no arguments, returns a plain struct
    unsafe { mallinfo2() }
}

/// Called once, before other threads exist
pub fn keep_small() {
    // SAFETY: documented parameter and value
    unsafe { mallopt(M_ARENA_MAX, 4) };
    let watch = || loop {
        std::thread::sleep(Duration::from_secs(60));
        let now = look();
        tracing::debug!(
            "memory: {} MB used, {} MB kept for later",
            (now.uordblks + now.hblkhd) >> 20,
            now.fordblks >> 20
        );
        if now.fordblks > WORTH_IT {
            // SAFETY: may be called from any thread
            unsafe { malloc_trim(1 << 20) };
        }
    };
    if let Err(e) = std::thread::Builder::new().name("memory".into()).spawn(watch) {
        tracing::warn!("memory: {e}");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_what_the_allocator_says() {
        let big = vec![1u8; 64 << 10];
        let info = look();
        assert!(info.uordblks >= big.len() && info.uordblks < 1 << 40, "the struct does not fit this glibc");
    }
}
