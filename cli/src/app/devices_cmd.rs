//! The `devices` subcommand: prints the paired devices, and with
//! `--discover` the devices found on the network, so that scripts (the file
//! manager integrations in `support/linux/context-menu`) can build their
//! "Send to ..." entries from it.
//!
//! Output formats:
//! - default: one `fingerprint<TAB>state<TAB>alias` line per device, with
//!   `state` being `online`, `offline` or `discovered`. Aliases are
//!   single-line sanitized, so a line never breaks.
//! - `--json`: `{"devices": [{fingerprint, alias, paired, online, hosts}]}`.

use super::{AppEvent, Network, discovery, spawn_staged_discovery, start_sender_network, stop_network};
use crate::sanitize;
use crate::storage::Repository;
use serde::Serialize;
use sharex::discovery::StatefulDevice;
use sharex::http::server::v2::ServerEventV2;
use std::collections::HashMap;
use std::time::Duration;
use tokio::sync::mpsc;
use tokio::time::Instant;

/// Upper bound for the whole network search.
const DISCOVERY_TIMEOUT: Duration = Duration::from_secs(8);

/// Time the peers get to answer after the staged discovery announced itself.
const SETTLE_TIME: Duration = Duration::from_millis(500);

#[derive(Debug, Eq, PartialEq, Serialize)]
pub(super) struct DeviceEntry {
    pub fingerprint: String,
    pub alias: String,
    pub paired: bool,
    pub online: bool,
    pub hosts: Vec<String>,
}

impl DeviceEntry {
    fn state(&self) -> &'static str {
        match (self.paired, self.online) {
            (_, true) if !self.paired => "discovered",
            (_, true) => "online",
            (_, false) => "offline",
        }
    }

    /// The tab-separated line; the alias cannot contain tabs or line breaks.
    fn tsv_line(&self) -> String {
        format!(
            "{}\t{}\t{}",
            self.fingerprint,
            self.state(),
            sanitize::single_line(&self.alias)
        )
    }
}

pub(super) async fn run(storage: Repository, discover: bool, json: bool) -> anyhow::Result<()> {
    let live = match discover {
        true => discover_devices(&storage).await?,
        false => Vec::new(),
    };
    let entries = build_entries(&storage, &live);
    if json {
        println!(
            "{}",
            serde_json::to_string_pretty(&serde_json::json!({ "devices": entries }))?
        );
    } else {
        for entry in &entries {
            println!("{}", entry.tsv_line());
        }
    }
    Ok(())
}

/// Paired devices first (ordered like the paired file), then the discovered
/// devices that are not paired.
pub(super) fn build_entries(storage: &Repository, live: &[StatefulDevice]) -> Vec<DeviceEntry> {
    let by_fingerprint: HashMap<&str, &StatefulDevice> = live
        .iter()
        .map(|stored| (stored.device.fingerprint.as_str(), stored))
        .collect();
    let mut entries: Vec<DeviceEntry> = storage
        .paired
        .iter()
        .map(|(fingerprint, paired)| {
            let stored = by_fingerprint.get(fingerprint.as_str());
            DeviceEntry {
                fingerprint: fingerprint.clone(),
                alias: stored
                    .map(|stored| stored.device.alias.clone())
                    .unwrap_or_else(|| paired.alias.clone()),
                paired: true,
                online: stored.is_some(),
                hosts: match stored {
                    Some(stored) => hosts_of(stored),
                    None => paired.channels.iter().map(|c| c.host.clone()).collect(),
                },
            }
        })
        .collect();
    for stored in live {
        if storage.paired.contains(&stored.device.fingerprint) {
            continue;
        }
        entries.push(DeviceEntry {
            fingerprint: stored.device.fingerprint.clone(),
            alias: stored.device.alias.clone(),
            paired: false,
            online: true,
            hosts: hosts_of(stored),
        });
    }
    entries
}

fn hosts_of(stored: &StatefulDevice) -> Vec<String> {
    stored
        .get_ranked_channels()
        .into_iter()
        .filter_map(|channel| Some(channel.http()?.host.clone()))
        .collect()
}

/// Runs the same staged discovery as `send --to` and returns what it found.
async fn discover_devices(storage: &Repository) -> anyhow::Result<Vec<StatefulDevice>> {
    let identity = storage.identity.clone();
    let (events_tx, mut events_rx) = mpsc::channel::<AppEvent>(64);
    let Network {
        server,
        server_stop_tx,
        server_tx: _,
        mut server_rx,
        discovery,
        mut discovery_rx,
        discovery_stop_tx,
    } = start_sender_network(&identity).await?;

    spawn_staged_discovery(
        discovery.clone(),
        events_tx.clone(),
        storage.paired.known_http_channels(),
        identity.port,
    );

    let deadline = tokio::time::sleep(DISCOVERY_TIMEOUT);
    tokio::pin!(deadline);
    loop {
        tokio::select! {
            Some(event) = events_rx.recv() => {
                if matches!(event, AppEvent::DiscoveryFinished) {
                    // Peers answer the announcement with a register request;
                    // keep listening briefly for those.
                    let settled = (Instant::now() + SETTLE_TIME).min(deadline.deadline());
                    deadline.as_mut().reset(settled);
                }
            }
            Some(event) = server_rx.recv() => {
                // Receiving is not possible here: dropping the responders of
                // a transfer request rejects it.
                if let ServerEventV2::Register { ip, info } = event {
                    discovery::device_confirmed(&discovery, &identity.fingerprint, ip.to_string(), info);
                }
            }
            Some(_) = discovery_rx.recv() => {}
            _ = &mut deadline => break,
        }
    }

    let devices = discovery.devices();
    stop_network(&server, Some(server_stop_tx), &discovery, discovery_stop_tx).await;
    Ok(devices)
}

#[cfg(test)]
mod tests {
    use super::DeviceEntry;

    fn entry(paired: bool, online: bool, alias: &str) -> DeviceEntry {
        DeviceEntry {
            fingerprint: "abc123".to_string(),
            alias: alias.to_string(),
            paired,
            online,
            hosts: vec!["192.168.1.2".to_string()],
        }
    }

    #[test]
    fn names_the_state_of_a_device() {
        assert_eq!(entry(true, true, "a").state(), "online");
        assert_eq!(entry(true, false, "a").state(), "offline");
        assert_eq!(entry(false, true, "a").state(), "discovered");
    }

    #[test]
    fn a_tsv_line_never_breaks() {
        let line = entry(true, true, "Evil\tName\nsecond line").tsv_line();

        assert_eq!(line, "abc123\tonline\tEvil Name second line");
        assert_eq!(line.matches('\t').count(), 2);
        assert!(!line.contains('\n'));
    }

    #[test]
    fn serializes_to_json() {
        let json = serde_json::to_value(entry(false, true, "Wise Cherry")).unwrap();

        assert_eq!(json["fingerprint"], "abc123");
        assert_eq!(json["alias"], "Wise Cherry");
        assert_eq!(json["paired"], false);
        assert_eq!(json["online"], true);
        assert_eq!(json["hosts"][0], "192.168.1.2");
    }
}
