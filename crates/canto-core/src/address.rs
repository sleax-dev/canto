//! Files as addresses the interface can load, and back.

use std::path::{Path, PathBuf};

/// "file:///home/a/b.png"; on Windows "file:///C:/a/b.png"
pub fn file_url(path: &Path) -> String {
    let text = path.to_string_lossy();
    let text = if cfg!(windows) { text.replace('\\', "/") } else { text.into_owned() };
    // Everything else may stay as it is, these would end the path
    let text = text.replace('%', "%25").replace('#', "%23").replace('?', "%3F");
    match text.strip_prefix("//") {
        Some(share) if cfg!(windows) => format!("file://{share}"),
        _ if text.starts_with('/') => format!("file://{text}"),
        _ => format!("file:///{text}"),
    }
}

/// None for anything that is not a file on this computer
pub fn file_path(address: &str) -> Option<PathBuf> {
    let text = address.strip_prefix("file://")?;
    let text = urlencoding::decode(text).map_or_else(|_| text.to_string(), |t| t.into_owned());
    if cfg!(windows) {
        return Some(PathBuf::from(match text.strip_prefix('/') {
            Some(drive) => drive.replace('/', "\\"),
            None => format!("//{text}").replace('/', "\\"),
        }));
    }
    Some(PathBuf::from(text))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn goes_there_and_back() {
        let paths: &[(&str, &str)] = if cfg!(windows) {
            &[(r"C:\Müzik\a #1 %20.jpg", "file:///C:/Müzik/a %231 %2520.jpg"), (r"\\nas\m\a.jpg", "file://nas/m/a.jpg")]
        } else {
            &[("/home/Müzik/a #1 %20.jpg", "file:///home/Müzik/a %231 %2520.jpg")]
        };
        for (path, url) in paths {
            assert_eq!(file_url(Path::new(path)), *url);
            assert_eq!(file_path(url).as_deref(), Some(Path::new(path)));
        }
        assert_eq!(file_path("https://example.com/a.jpg"), None);
    }
}
