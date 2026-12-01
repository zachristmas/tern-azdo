//! Where the view was, so a restart (an update, a closed pane) comes back to the same pull request, tab and file.
//!
//! Each running view writes what it shows to `panes/<pane id>.json` next to `config.json`, and to `panes/last.json` for a pane
//! opened later. The state is a `go` command (see `app::steer`) plus the list filters, so restoring it is the same move a
//! script makes from outside.

use std::{
	path::PathBuf,
	time::{Duration, SystemTime},
};

use serde_json::Value;

use crate::config;

/// Which saved state a new view starts from.
pub enum Resume {
	/// The view that wrote last.
	Last,
	/// A pane's own state (`--resume <pane id>`); a pane with none starts at the list.
	Pane(String),
	/// Nothing: start at the list (`--fresh`, `--demo`).
	Fresh,
}

fn dir() -> PathBuf {
	config::dir().join("panes")
}

fn file(name: &str) -> PathBuf {
	let safe: String = name.chars().filter(char::is_ascii_alphanumeric).collect();
	dir().join(format!("{safe}.json"))
}

/// Save the state for this pane (when it has an id) and as the last.
pub fn write(pane: Option<&str>, state: &Value) {
	let _ = std::fs::create_dir_all(dir());
	let text = state.to_string();
	if let Some(id) = pane.filter(|p| !p.is_empty()) {
		let _ = std::fs::write(file(id), &text);
	}
	let _ = std::fs::write(file("last"), text);
}

fn read(path: PathBuf) -> Option<Value> {
	serde_json::from_str(&std::fs::read_to_string(path).ok()?).ok()
}

/// The state the last view wrote.
pub fn last() -> Option<Value> {
	read(file("last"))
}

/// A pane's saved state, removed once read: the new pane owns it from here.
pub fn take(id: &str) -> Option<Value> {
	let path = file(id);
	let state = read(path.clone());
	let _ = std::fs::remove_file(path);
	state
}

/// Drop a pane's state, for a view the user quit.
pub fn forget(pane: Option<&str>) {
	if let Some(id) = pane.filter(|p| !p.is_empty()) {
		let _ = std::fs::remove_file(file(id));
	}
}

/// Remove panes' states nobody resumed for a week (their panes are gone), keeping `last`.
pub fn prune() {
	let Ok(entries) = std::fs::read_dir(dir()) else { return };
	let old = |m: &std::fs::Metadata| m.modified().ok().and_then(|t| SystemTime::now().duration_since(t).ok()).is_some_and(|age| age > Duration::from_secs(7 * 86_400));
	for e in entries.flatten() {
		if e.file_name() != "last.json" && e.metadata().is_ok_and(|m| old(&m)) {
			let _ = std::fs::remove_file(e.path());
		}
	}
}

#[cfg(test)]
mod tests {
	use super::*;

	#[test]
	fn a_pane_id_cannot_climb_out_of_the_folder() {
		let p = file("../../x/1234");
		assert_eq!(p.file_name().and_then(|n| n.to_str()), Some("x1234.json"));
		assert_eq!(p.parent(), Some(dir().as_path()));
	}
}
