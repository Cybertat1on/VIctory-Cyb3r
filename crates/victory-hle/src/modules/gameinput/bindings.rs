use super::{
    A, B, DOWN, KeyState, LEFT, LEFT_SHOULDER, LEFT_STICK, MENU, PadState, RIGHT, RIGHT_SHOULDER,
    RIGHT_STICK, UP, VIEW, X, Y, merged,
};

const DEFAULTS: &str = include_str!("../../../../../scripts/key-bindings.default.cfg");

macro_rules! actions {
    ($($action:ident => $name:literal),+ $(,)?) => {
        #[derive(Clone, Copy, Debug, PartialEq, Eq)]
        pub(super) enum Action { $($action),+ }

        impl Action {
            const NAMES: &[(&str, Self)] = &[$(($name, Self::$action)),+];
        }
    };
}

actions! {
    Menu => "common.menu",
    Confirm => "common.confirm",
    Back => "common.back",
    View => "common.view",
    DpadUp => "common.dpad_up",
    DpadDown => "common.dpad_down",
    DpadLeft => "common.dpad_left",
    DpadRight => "common.dpad_right",
    LookUp => "common.look_up",
    LookDown => "common.look_down",
    LookLeft => "common.look_left",
    LookRight => "common.look_right",
    DriveToggle => "common.drive_toggle",
    VehicleIntent => "common.vehicle_intent",
    BothSticks => "common.both_sticks",
    Forward => "foot.forward",
    Backward => "foot.backward",
    Left => "foot.left",
    Right => "foot.right",
    Sprint => "foot.sprint",
    Stealth => "foot.stealth",
    Character => "foot.character",
    Jump => "foot.jump",
    FootEnterExit => "foot.enter_exit",
    Interact => "foot.interact",
    WeaponWheel => "foot.weapon_wheel",
    Cover => "foot.cover",
    Melee => "foot.melee",
    Aim => "foot.aim",
    Fire => "foot.fire",
    LookBehind => "foot.look_behind",
    Accelerate => "vehicle.accelerate",
    BrakeReverse => "vehicle.brake_reverse",
    SteerLeft => "vehicle.steer_left",
    SteerRight => "vehicle.steer_right",
    Handbrake => "vehicle.handbrake",
    Horn => "vehicle.horn",
    VehicleEnterExit => "vehicle.enter_exit",
    VehicleWeaponWheel => "vehicle.weapon_wheel",
    VehicleLookBehind => "vehicle.look_behind",
    VehicleMelee => "vehicle.melee",
    VehicleCharacter => "vehicle.character",
    Headlights => "vehicle.headlights",
    VehicleFire => "vehicle.fire",
}

const COMMON_BUTTONS: &[(Action, u32)] = &[
    (Action::Menu, MENU),
    (Action::Confirm, A),
    (Action::Back, B),
    (Action::View, VIEW),
    (Action::DpadUp, UP),
    (Action::DpadDown, DOWN),
    (Action::DpadLeft, LEFT),
    (Action::DpadRight, RIGHT),
];
const FOOT_BUTTONS: &[(Action, u32)] = &[
    (Action::Sprint, LEFT_STICK),
    (Action::Stealth, B),
    (Action::Character, DOWN),
    (Action::Jump, A),
    (Action::Interact, Y),
    (Action::WeaponWheel, LEFT_SHOULDER),
    (Action::Cover, RIGHT_SHOULDER),
    (Action::Melee, X),
    (Action::LookBehind, RIGHT_STICK),
];
const VEHICLE_BUTTONS: &[(Action, u32)] = &[
    (Action::Handbrake, A),
    (Action::Horn, LEFT_STICK),
    (Action::VehicleWeaponWheel, LEFT_SHOULDER),
    (Action::VehicleLookBehind, RIGHT_STICK),
    (Action::VehicleMelee, X),
    (Action::VehicleCharacter, DOWN),
    (Action::Headlights, B),
    // In-vehicle firing uses the bumper; RT is throttle.
    (Action::VehicleFire, RIGHT_SHOULDER),
];

pub(super) struct Bindings {
    keys: [Vec<u8>; Action::NAMES.len()],
}

impl Default for Bindings {
    fn default() -> Self {
        let mut bindings = Self {
            keys: std::array::from_fn(|_| Vec::new()),
        };
        bindings.apply(DEFAULTS, |_| unreachable!("invalid bundled key binding"));
        bindings
    }
}

impl Bindings {
    fn apply(&mut self, text: &str, mut invalid: impl FnMut(usize)) {
        for (index, line) in text.trim_start_matches('\u{feff}').lines().enumerate() {
            let line = line.split('#').next().unwrap_or_default().trim();
            if !line.is_empty() && !self.apply_line(line) {
                invalid(index + 1);
            }
        }
    }

    fn apply_line(&mut self, line: &str) -> bool {
        let Some((name, list)) = line.split_once('=') else {
            return false;
        };
        let Some((_, action)) = Action::NAMES
            .iter()
            .find(|(id, _)| id.eq_ignore_ascii_case(name.trim()))
        else {
            return false;
        };
        let mut keys = Vec::new();
        let list = list.trim();
        if !list.is_empty() {
            for piece in list.split(',') {
                let Ok(key) = piece.trim().parse::<u8>() else {
                    return false;
                };
                let keyboard = (8..=254).contains(&key) && !matches!(key, 16..=18 | 112 | 120);
                if !(keyboard || matches!(key, 1 | 2 | 4 | 5 | 6)) || keys.contains(&key) {
                    return false;
                }
                keys.push(key);
            }
        }
        self.keys[*action as usize] = keys;
        true
    }

    pub(super) fn held(&self, action: Action, input: &Input<'_>) -> bool {
        self.keys[action as usize]
            .iter()
            .any(|&key| input.held(key))
    }

    pub(super) fn vehicle_intent(&self, input: &Input<'_>, driving: bool) -> bool {
        let enter_exit = if driving {
            Action::VehicleEnterExit
        } else {
            Action::FootEnterExit
        };
        self.held(Action::VehicleIntent, input) || self.held(enter_exit, input)
    }

    pub(super) fn pad(
        &self,
        input: &Input<'_>,
        mouse_look: PadState,
        driving: bool,
        vehicle_intent: bool,
    ) -> PadState {
        let map = if driving {
            VEHICLE_BUTTONS
        } else {
            FOOT_BUTTONS
        };
        let on = |action| f32::from(u8::from(self.held(action, input)));
        let mut pad = PadState {
            buttons: COMMON_BUTTONS
                .iter()
                .chain(map)
                .filter(|(action, _)| self.held(*action, input))
                .fold(0, |all, (_, bit)| all | bit),
            right_x: on(Action::LookRight) - on(Action::LookLeft),
            right_y: on(Action::LookUp) - on(Action::LookDown),
            ..PadState::default()
        };
        if vehicle_intent || input.scripted_interaction {
            pad.buttons |= Y;
        }
        if driving && !self.held(Action::BothSticks, input) {
            pad.left_x = on(Action::SteerRight) - on(Action::SteerLeft);
            pad.left_trigger = on(Action::BrakeReverse);
            pad.right_trigger = on(Action::Accelerate);
        } else {
            pad.left_x = on(Action::Right) - on(Action::Left);
            pad.left_y = on(Action::Forward) - on(Action::Backward);
            if !self.held(Action::BothSticks, input) {
                pad.left_trigger = on(Action::Aim);
                pad.right_trigger = on(Action::Fire);
            }
        }
        merged(pad, mouse_look)
    }
}

#[cfg(windows)]
pub(super) fn active() -> &'static Bindings {
    use std::path::PathBuf;
    use std::sync::LazyLock;

    static BINDINGS: LazyLock<Bindings> = LazyLock::new(|| {
        let mut bindings = Bindings::default();
        let explicit = std::env::var_os("VICTORY_KEY_BINDINGS")
            .filter(|path| !path.is_empty())
            .map(PathBuf::from);
        let path = explicit.clone().or_else(|| {
            std::env::var_os("VICTORY_HOME")
                .filter(|home| !home.is_empty())
                .map(PathBuf::from)
                .or_else(|| {
                    std::env::var_os("LOCALAPPDATA").map(|base| PathBuf::from(base).join("victory"))
                })
                .map(|home| home.join("key-bindings.cfg"))
        });
        if let Some(path) = path {
            match std::fs::read_to_string(&path) {
                Ok(text) => {
                    bindings.apply(&text, |line| tracing::warn!(file = %path.display(), line, "ignored invalid key binding"));
                    tracing::info!(file = %path.display(), "loaded keyboard and mouse bindings");
                }
                Err(error)
                    if error.kind() != std::io::ErrorKind::NotFound || explicit.is_some() =>
                {
                    tracing::warn!(file = %path.display(), %error, "could not read key bindings; using defaults");
                }
                Err(_) => {}
            }
        }
        bindings
    });
    &BINDINGS
}

pub(super) struct Input<'a> {
    pub(super) keys: &'a [KeyState],
    /// Mouse button codes 1, 2, 4, 5 and 6, sampled only while captured.
    pub(super) mouse: u8,
    /// Old replay files use E as the pad's Y without changing driving mode.
    pub(super) scripted_interaction: bool,
}

impl Input<'_> {
    fn held(&self, key: u8) -> bool {
        if key < 8 {
            return self.mouse & (1 << key) != 0;
        }
        if key == b'E' && self.scripted_interaction {
            return false;
        }
        // Alt+Tab belongs to Windows. Neither key should open an in-game wheel.
        if matches!(key, 9 | 164 | 165)
            && self.keys.iter().any(|key| key.virtual_key == 9)
            && self
                .keys
                .iter()
                .any(|key| matches!(key.virtual_key, 164 | 165))
        {
            return false;
        }
        self.keys.iter().any(|entry| entry.virtual_key == key)
    }
}

/// GameInput has no vehicle or title pause state. Change layouts after an
/// enter/exit key is released, and allow an explicit correction. Recognize
/// the mapped pause/back keys locally to avoid accidental context changes.
#[derive(Default)]
pub(super) struct DriveMode {
    pub(super) driving: bool,
    paused: bool,
    focused: bool,
    intent_held: bool,
    manual_held: bool,
    pause_held: bool,
    back_held: bool,
    pending: bool,
}

impl DriveMode {
    pub(super) fn starting(driving: bool) -> Self {
        Self { driving, ..Self::default() }
    }

    /// Returns whether to send the enter/exit button for this poll. A
    /// held key through focus loss or a settings-menu switch is ignored
    /// until pressed again.
    pub(super) fn update(
        &mut self,
        accepts: bool,
        intent: bool,
        manual: bool,
        pause: bool,
        back: bool,
    ) -> bool {
        if !accepts {
            self.focused = false;
            self.pending = false;
            return false;
        }
        let (was_intent, was_manual, was_pause, was_back) = (
            self.intent_held,
            self.manual_held,
            self.pause_held,
            self.back_held,
        );
        (
            self.intent_held,
            self.manual_held,
            self.pause_held,
            self.back_held,
        ) = (intent, manual, pause, back);
        if !std::mem::replace(&mut self.focused, true) {
            return false;
        }
        if pause && !was_pause {
            self.paused = !self.paused;
            self.pending = false;
            return false;
        }
        if manual && !was_manual {
            self.driving = !self.driving;
            self.paused = false;
            self.pending = false;
            return false;
        }
        if self.paused {
            self.paused = !back || was_back;
            return false;
        }
        if intent && !was_intent {
            self.pending = true;
        } else if !intent && std::mem::take(&mut self.pending) {
            self.driving = !self.driving;
        }
        intent && self.pending
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn keys(values: &[u8]) -> Vec<KeyState> {
        values
            .iter()
            .map(|&virtual_key| KeyState {
                virtual_key,
                ..Default::default()
            })
            .collect()
    }

    #[test]
    fn bundled_layout_has_all_actions_and_preserves_foot_aliases() {
        let bindings = Bindings::default();
        assert!(bindings.keys.iter().all(|keys| !keys.is_empty()));
        let keys = keys(&[b'W', b'A', b'E', b'Z', b'C', 160, 162, 164, 32, 13, 27]);
        let input = Input {
            keys: &keys,
            mouse: 0,
            scripted_interaction: false,
        };
        let walking = bindings.pad(&input, PadState::default(), false, false);
        assert_eq!(walking.buttons, MENU | A | B | LEFT_STICK | DOWN | Y);
        assert_eq!((walking.left_x, walking.left_y), (-1.0, 1.0));
        assert_eq!((walking.left_trigger, walking.right_trigger), (1.0, 1.0));
        let driving = bindings.pad(&input, PadState::default(), true, true);
        assert_eq!(driving.buttons, MENU | A | LEFT_STICK | DOWN | Y);
        assert_eq!((driving.left_x, driving.left_y), (-1.0, 0.0));
        assert_eq!((driving.left_trigger, driving.right_trigger), (0.0, 1.0));
    }

    #[test]
    fn driving_uses_w_and_s_and_respects_saved_trigger_aliases() {
        let mut bindings = Bindings::default();
        let brake = keys(b"S");
        let c_z = keys(b"CZ");
        let driving = |bindings: &Bindings, keys: &[KeyState]| {
            let input = Input { keys, mouse: 0, scripted_interaction: false };
            let pad = bindings.pad(&input, PadState::default(), true, false);
            (pad.left_trigger, pad.right_trigger, pad.left_y)
        };
        assert_eq!(driving(&bindings, &brake), (1.0, 0.0, 0.0));
        assert_eq!(driving(&bindings, &c_z), (0.0, 0.0, 0.0));
        bindings.apply("vehicle.accelerate=87,67\nvehicle.brake_reverse=83,90\n", |_| {
            unreachable!("valid saved key binding")
        });
        assert_eq!(driving(&bindings, &c_z), (1.0, 1.0, 0.0));
    }

    #[test]
    fn loaded_vehicle_start_keeps_manual_layout_toggle() {
        let mut mode = DriveMode::starting(true);
        assert!(mode.driving);
        mode.update(true, false, false, false, false);
        assert!(mode.driving);
        mode.update(true, false, true, false, false);
        assert!(!mode.driving);
    }

    #[test]
    fn remapped_enter_exit_switches_layout_on_release_and_w_dispatches_throttle() {
        let mut bindings = Bindings::default();
        bindings.apply("foot.enter_exit=84\nvehicle.enter_exit=85", |_| {
            unreachable!("valid key binding")
        });
        let mut mode = DriveMode::default();
        let mut sample = |values: &[u8]| {
            let keys = keys(values);
            let input = Input { keys: &keys, mouse: 0, scripted_interaction: false };
            let send_y = mode.update(
                true, bindings.vehicle_intent(&input, mode.driving), false, false, false,
            );
            bindings.pad(&input, PadState::default(), mode.driving, send_y)
        };

        assert_eq!(sample(b"").buttons, 0);
        assert_eq!(sample(b"T").buttons, Y);
        assert_eq!(sample(b"WA").right_trigger, 1.0);
        assert_eq!(sample(b"WA").left_x, -1.0);
        assert_eq!(sample(b"SD").left_trigger, 1.0);
        assert_eq!(sample(b"SD").left_x, 1.0);
        assert_eq!(sample(b"U").buttons, Y);
        assert_eq!(sample(b"W").left_y, 1.0);
        assert_eq!(sample(b"W").right_trigger, 0.0);
    }

    #[test]
    fn holding_both_sticks_uses_wasd_and_ijkl_without_trigger_input() {
        let bindings = Bindings::default();
        let keys = keys(&[163, b'W', b'D', b'J', b'K']);
        let input = Input { keys: &keys, mouse: 0, scripted_interaction: false };
        let pad = bindings.pad(&input, PadState::default(), true, false);
        assert_eq!((pad.left_x, pad.left_y), (1.0, 1.0));
        assert_eq!((pad.right_x, pad.right_y), (-1.0, -1.0));
        assert_eq!((pad.left_trigger, pad.right_trigger), (0.0, 0.0));
    }

    #[test]
    fn overrides_validate_vk_and_can_clear_or_use_mouse() {
        let mut bindings = Bindings::default();
        let mut invalid = Vec::new();
        bindings.apply(
            "\u{feff}Foot.Jump=5,75 # two alternatives\nfoot.melee=\ncommon.drive_toggle=120\nfoot.aim=90,90\n",
            |line| invalid.push(line),
        );
        assert_eq!(invalid, [3, 4]);
        let keys = keys(b"GR ");
        let input = Input {
            keys: &keys,
            mouse: 1 << 5,
            scripted_interaction: false,
        };
        assert!(bindings.held(Action::DriveToggle, &input));
        let pad = bindings.pad(
            &input,
            PadState {
                right_x: 0.7,
                ..PadState::default()
            },
            false,
            false,
        );
        assert_eq!(pad.buttons, A);
        assert_eq!(pad.right_x, 0.7);
    }

    #[test]
    fn mouse_uses_combat_controls_without_accelerating_the_car() {
        let bindings = Bindings::default();
        let input = Input {
            keys: &[],
            mouse: (1 << 1) | (1 << 2),
            scripted_interaction: false,
        };
        let foot = bindings.pad(&input, PadState::default(), false, false);
        assert_eq!((foot.left_trigger, foot.right_trigger), (1.0, 1.0));
        let vehicle = bindings.pad(&input, PadState::default(), true, false);
        assert_eq!((vehicle.left_trigger, vehicle.right_trigger), (0.0, 0.0));
        assert_eq!(vehicle.buttons, RIGHT_SHOULDER);
    }

    #[test]
    fn holding_vehicle_intent_changes_mode_once_on_release() {
        let mut mode = DriveMode::default();
        assert!(!mode.update(true, false, false, false, false));
        assert!(mode.update(true, true, false, false, false));
        assert!(mode.update(true, true, false, false, false));
        assert!(!mode.driving);
        assert!(!mode.update(true, false, false, false, false));
        assert!(mode.driving);
        mode.update(true, false, true, false, false);
        mode.update(true, false, true, false, false);
        assert!(!mode.driving);
    }

    #[test]
    fn pause_focus_loss_and_legacy_replay_do_not_switch_layout() {
        let mut mode = DriveMode::default();
        mode.update(true, false, false, false, false);
        assert!(mode.update(true, true, false, false, false));
        mode.update(false, false, false, false, false);
        assert!(!mode.update(true, true, false, false, false));
        mode.update(true, false, false, false, false);
        mode.update(true, false, false, true, false);
        assert!(!mode.update(true, true, false, false, false));
        mode.update(true, false, false, false, true);
        assert!(!mode.driving);
        let keys = keys(b"E");
        let input = Input {
            keys: &keys,
            mouse: 0,
            scripted_interaction: true,
        };
        assert_eq!(
            Bindings::default()
                .pad(&input, PadState::default(), false, false)
                .buttons,
            Y
        );
    }
}
