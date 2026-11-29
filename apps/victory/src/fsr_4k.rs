//! Series X SDR 4K profiles for the title's PC FidelityFX dispatch.
use anyhow::{Context, Result, ensure};
use victory_loader::PreparedImage;

const RETAIL_BUILD: &str = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93";
const SDR_MODE: u32 = 0x0615_c100;
const STOCK_SDR_MODE: [u8; 16] = [0, 15, 0, 0, 112, 8, 0, 0, 60, 0, 0, 0, 1, 0, 0, 0];

// The title applies its saved output size (4K on a Series X) instead of the
// display mode the host reports. These sites make the 1080p profile write
// 1920x1080 into that setting and keep the smaller back buffers from
// tripping the 4K pool check. Ported from maren-halv/VIctory-Fast's
// resolution patch at 2472db10 (GPL-3.0-or-later).
const OUTPUT_RVA: u32 = 0x0224_352b;
const OUTPUT_SITE: &[u8] = &[
    0x8b, 0x0d, 0x9b, 0x03, 0x70, 0x08, // mov ecx, [screen width]
    0x8b, 0x86, 0x04, 0x02, 0x00, 0x00, // mov eax, [settings+204h]
    0x39, 0xc1, 0x75, 0x0d, // cmp ecx, eax ; jne
    0x8b, 0x96, 0x08, 0x02, 0x00, 0x00, // mov edx, [settings+208h]
    0xe8, 0xea, 0x4b, 0x23, 0x00, 0xeb, 0x20, // call screen-size setter ; jmp end
    0x8b, 0xbe, 0x08, 0x02, 0x00, 0x00, // mov edi, [settings+208h]
    0x8b, 0x2d, 0x7c, 0x03, 0x70, 0x08, // mov ebp, [screen height]
    0x89, 0xc1, 0x89, 0xfa, // mov ecx, eax ; mov edx, edi
    0xe8, 0xd3, 0x4b, 0x23, 0x00, // call screen-size setter
    0x39, 0xfd, 0x74, 0x07, 0xb1, 0x01, // cmp ebp, edi ; je ; mov cl, 1
    0xe8, 0x38, 0x8e, 0xb4, 0xfe, // call height-changed
];
const POOL_CHECK_RVA: u32 = 0x0247_af25;
const POOL_CHECK_SITE: &[u8] = &[0x48, 0x3d, 0xff, 0xff, 0x1f, 0x00, 0x76, 0x01, 0xcc];
const SET_SCREEN_SIZE: usize = 0x0247_8130;
const SCREEN_HEIGHT: usize = 0x0a94_38d0;
const HEIGHT_CHANGED: usize = 0x00d8_c3a0;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum FsrOutput {
    P1080,
    P4k,
}

impl FsrOutput {
    pub(super) fn dims(self) -> [u32; 2] {
        match self {
            Self::P1080 => [1920, 1080],
            Self::P4k => [3840, 2160],
        }
    }

    pub(super) fn tag(self) -> &'static str {
        match self {
            Self::P1080 => "1080p",
            Self::P4k => "4k",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum FsrPreset {
    Quality,
    Balanced,
    Performance,
}

impl FsrPreset {
    pub(super) fn requested() -> Result<Option<(Self, FsrOutput)>> {
        Self::requested_with(|name| std::env::var(name))
    }

    fn requested_with<F>(mut lookup: F) -> Result<Option<(Self, FsrOutput)>>
    where
        F: FnMut(&str) -> Result<String, std::env::VarError>,
    {
        if let Some(p) = Self::from_env_with("VICTORY_FSR_1080P", &mut lookup)? {
            return Ok(Some((p, FsrOutput::P1080)));
        }
        if let Some(p) = Self::from_env_with("VICTORY_FSR_4K", &mut lookup)? {
            return Ok(Some((p, FsrOutput::P4k)));
        }
        Ok(None)
    }

    fn from_env_with<F>(var: &str, lookup: &mut F) -> Result<Option<Self>>
    where
        F: FnMut(&str) -> Result<String, std::env::VarError>,
    {
        match lookup(var) {
            Err(std::env::VarError::NotPresent) => Ok(None),
            Ok(name) if name.trim() == "0" || name.trim().is_empty() => Ok(None),
            Ok(name) => Self::from_name(&name.trim().to_ascii_lowercase())
                .map(Some)
                .with_context(|| {
                    format!("{var}={name}: expected quality, balanced, performance or 0")
                }),
            Err(error) => Err(error.into()),
        }
    }

    pub(super) fn from_name(name: &str) -> Option<Self> {
        match name {
            "quality" => Some(Self::Quality),
            "balanced" => Some(Self::Balanced),
            "performance" => Some(Self::Performance),
            _ => None,
        }
    }

    pub(super) fn name(self) -> &'static str {
        match self {
            Self::Quality => "quality",
            Self::Balanced => "balanced",
            Self::Performance => "performance",
        }
    }

    // AMD SDK FFX_UPSCALE_QUALITY_MODE values and ratios.
    pub(super) fn mode(self) -> u8 {
        match self {
            Self::Quality => 1,
            Self::Balanced => 2,
            Self::Performance => 3,
        }
    }

    pub(super) fn render_scale(self) -> f32 {
        match self {
            Self::Quality => 2.0 / 3.0,
            Self::Balanced => 1.0 / 1.7,
            Self::Performance => 0.5,
        }
    }

    pub(super) fn render_size(self, output: FsrOutput) -> [u32; 2] {
        let [w, h] = output.dims();
        [w as f32, h as f32].map(|size| (size * self.render_scale()) as u32)
    }
}

pub(super) fn prepare_fsr(
    image: &mut PreparedImage,
    preset: FsrPreset,
    output: FsrOutput,
) -> Result<()> {
    ensure!(
        image.original_hash.to_hex().as_str() == RETAIL_BUILD,
        "FSR profile is unavailable for this retail game build"
    );
    ensure!(
        *field::<16>(image, SDR_MODE)? == STOCK_SDR_MODE,
        "Unexpected Series X SDR mode"
    );
    ensure!(
        *field::<4>(image, 0x0615_d95c)? == (2.0f32 / 3.0).to_le_bytes(),
        "Unexpected Series X FSR scene scale"
    );
    ensure!(
        *field::<8>(image, 0x007e_9421)? == [0xb8, 6, 0, 0, 0, 0x0f, 0x45, 0xc1],
        "Unexpected Series X temporal renderer selection"
    );
    ensure!(
        *field::<14>(image, 0x028e_f69a)?
            == [
                0x0f, 0xb6, 0xc0, 0x41, 0x89, 0x86, 0x90, 0, 0, 0, 0x84, 0xc0, 0x75, 0x0a
            ],
        "Unexpected Series X FSR render size selection"
    );
    const NATIVE_LOAD: u32 = 0x028e_f6a8;
    const QUALITY_LOAD: u32 = 0x028e_f6b2;
    if preset != FsrPreset::Quality {
        ensure!(
            *field::<10>(image, NATIVE_LOAD)?
                == [0xc5, 0xfa, 0x10, 0x05, 0x28, 0x78, 0x6d, 0x03, 0xeb, 0x08]
                && *field::<8>(image, QUALITY_LOAD)?
                    == [0xc5, 0xfa, 0x10, 0x05, 0xa2, 0xe2, 0x86, 0x03],
            "Unexpected Series X FSR scale instructions"
        );
    }
    let [ow, oh] = output.dims();
    if output != FsrOutput::P4k {
        ensure!(
            &field_slice(image, OUTPUT_RVA, OUTPUT_SITE.len())?[..] == OUTPUT_SITE,
            "Unexpected Series X output-size site"
        );
        ensure!(
            &field_slice(image, POOL_CHECK_RVA, POOL_CHECK_SITE.len())?[..] == POOL_CHECK_SITE,
            "Unexpected Series X back-buffer pool check"
        );

        let mode = field::<16>(image, SDR_MODE)?;
        mode[..4].copy_from_slice(&ow.to_le_bytes());
        mode[4..8].copy_from_slice(&oh.to_le_bytes());
        field_slice(image, OUTPUT_RVA, OUTPUT_SITE.len())?.copy_from_slice(&output_code(ow, oh));
        field_slice(image, POOL_CHECK_RVA, POOL_CHECK_SITE.len())?[..8]
            .copy_from_slice(&pool_check_code());

        // The 1080p path jumps the 4K-sized back-buffer check. Keep the
        // Series X reservation at 30 MiB (0x01E0_0000): 64 MiB left 34 MiB
        // unused, 34 MiB left 4 MiB unused.
        let reservation = field::<5>(image, 0x0247_ad4a)?;
        ensure!(
            *reservation == [0xb9, 0, 0, 0, 4],
            "Unexpected Series X scanout reservation"
        );
        const POOL_1080P: u32 = 0x01E0_0000;
        reservation[1..].copy_from_slice(&POOL_1080P.to_le_bytes());

        const UI_VIEWPORT_LOAD: u32 = 0x0580_48d4;
        let viewport = field::<8>(image, UI_VIEWPORT_LOAD)?;
        ensure!(
            *viewport == [0xc5, 0xfb, 0x10, 0x0d, 0x10, 0xf0, 0x13, 0x05],
            "Unexpected Settings viewport size load"
        );
        let displacement = (SDR_MODE as i32) - (UI_VIEWPORT_LOAD as i32 + 8);
        viewport[4..].copy_from_slice(&displacement.to_le_bytes());
    }
    // The original selector has already run its capability check. An
    // explicit FSR session uses renderer 7 every time it queries this.
    *field::<8>(image, 0x007e_9421)? = [0xb8, 7, 0, 0, 0, 0x90, 0x90, 0x90];
    // Record the SDK mode and jump to the scaled-scene branch.
    *field::<14>(image, 0x028e_f69a)? = [
        0xb8,
        preset.mode(),
        0,
        0,
        0,
        0x41,
        0x89,
        0x86,
        0x90,
        0,
        0,
        0,
        0xeb,
        0x0a,
    ];
    if preset != FsrPreset::Quality {
        let local_scale = NATIVE_LOAD + 4;
        *field::<4>(image, local_scale)? = preset.render_scale().to_le_bytes();
        let displacement = local_scale as i32 - (QUALITY_LOAD as i32 + 8);
        *field::<4>(image, QUALITY_LOAD + 4)? = displacement.to_le_bytes();
    }
    let [rw, rh] = preset.render_size(output);
    println!(
        "fsr 4.1.2      preset={} ({}x{} -> {}x{}, quality_mode={})",
        preset.name(),
        rw,
        rh,
        ow,
        oh,
        preset.mode()
    );
    Ok(())
}

fn output_code(width: u32, height: u32) -> Vec<u8> {
    fn rel(to: usize, next: usize) -> [u8; 4] {
        ((to as i64 - next as i64) as i32).to_le_bytes()
    }

    let at = OUTPUT_RVA as usize;
    let mut code = Vec::with_capacity(OUTPUT_SITE.len());
    code.push(0xb8); // mov eax, width
    code.extend(width.to_le_bytes());
    code.extend([0x89, 0x86, 0x04, 0x02, 0x00, 0x00]); // mov [settings+204h], eax
    code.push(0xbf); // mov edi, height
    code.extend(height.to_le_bytes());
    code.extend([0x89, 0xbe, 0x08, 0x02, 0x00, 0x00]); // mov [settings+208h], edi
    code.extend([0x8b, 0x2d]); // mov ebp, [screen height]
    code.extend(rel(SCREEN_HEIGHT, at + code.len() + 4));
    code.extend([0x89, 0xc1, 0x89, 0xfa]); // mov ecx, eax ; mov edx, edi
    code.push(0xe8); // call screen-size setter
    code.extend(rel(SET_SCREEN_SIZE, at + code.len() + 4));
    let end = OUTPUT_SITE.len();
    code.extend([0x39, 0xfd, 0x74, (end - (code.len() + 4)) as u8]);
    code.extend([0xb1, 0x01, 0xe8]);
    code.extend(rel(HEIGHT_CHANGED, at + code.len() + 4));
    code.extend([0xeb, (end - (code.len() + 2)) as u8]);
    code.resize(end, 0xcc);
    code
}

fn pool_check_code() -> Vec<u8> {
    let mut code = POOL_CHECK_SITE[..8].to_vec();
    code[6] = 0xeb; // jump over the 4K-only pool assertion
    code
}

fn field<const N: usize>(image: &mut PreparedImage, rva: u32) -> Result<&mut [u8; N]> {
    field_slice(image, rva, N)?
        .try_into()
        .context("Invalid display profile field length")
}

fn field_slice(image: &mut PreparedImage, rva: u32, len: usize) -> Result<&mut [u8]> {
    let offset = image
        .info
        .rva_to_file_offset(rva)
        .context("Display profile field missing")? as usize;
    image
        .bytes
        .get_mut(offset..offset + len)
        .context("Incomplete display profile field")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_output_block_is_the_titles() {
        let bytes = OUTPUT_SITE;
        assert_eq!(bytes.len(), 61);
        let target = |op_end: usize| {
            (OUTPUT_RVA as usize + op_end) as i64
                + i64::from(i32::from_le_bytes(
                    bytes[op_end - 4..op_end].try_into().unwrap(),
                ))
        };
        assert_eq!(target(27), SET_SCREEN_SIZE as i64);
        assert_eq!(target(50), SET_SCREEN_SIZE as i64);
        assert_eq!(target(61), HEIGHT_CHANGED as i64);
        assert_eq!(target(41), SCREEN_HEIGHT as i64);
        assert_eq!(target(6), (SCREEN_HEIGHT - 4) as i64, "the width before it");
        assert_eq!((bytes[14], 16 + bytes[15] as usize), (0x75, 29));
        assert_eq!((bytes[27], 29 + bytes[28] as usize), (0xeb, 61));
        assert_eq!((bytes[52], 54 + bytes[53] as usize), (0x74, 61));
    }

    #[test]
    fn fsr_1080p_env_selects_the_1080p_output() {
        let requested = FsrPreset::requested_with(|name| match name {
            "VICTORY_FSR_1080P" => Ok("performance".to_owned()),
            _ => Err(std::env::VarError::NotPresent),
        })
        .unwrap();
        assert_eq!(requested, Some((FsrPreset::Performance, FsrOutput::P1080)));
        assert_eq!(FsrOutput::P1080.dims(), [1920, 1080]);
    }

    #[test]
    fn output_patch_sets_the_title_to_1080p() {
        let code = output_code(1920, 1080);
        assert_eq!(code.len(), OUTPUT_SITE.len());
        assert_eq!(&code[1..5], &1920u32.to_le_bytes());
        assert_eq!(&code[12..16], &1080u32.to_le_bytes());
        assert_eq!(&code[5..11], &[0x89, 0x86, 0x04, 0x02, 0x00, 0x00]);
        assert_eq!(&code[16..22], &[0x89, 0xbe, 0x08, 0x02, 0x00, 0x00]);

        let target = |op_end: usize| {
            (OUTPUT_RVA as usize + op_end) as i64
                + i64::from(i32::from_le_bytes(
                    code[op_end - 4..op_end].try_into().unwrap(),
                ))
        };
        assert_eq!(target(28), SCREEN_HEIGHT as i64);
        assert_eq!(target(37), SET_SCREEN_SIZE as i64);
        assert_eq!(target(48), HEIGHT_CHANGED as i64);
        assert_eq!(41 + code[40] as usize, code.len());
        assert_eq!(50 + code[49] as usize, code.len());
        assert!(code[50..].iter().all(|&byte| byte == 0xcc));
        assert_eq!(
            pool_check_code(),
            [0x48, 0x3d, 0xff, 0xff, 0x1f, 0x00, 0xeb, 0x01]
        );
    }

    #[test]
    fn fsr_1080p_overrides_the_titles_saved_4k_output() {
        let Some(path) = std::env::var_os("VICTORY_DISPLAY_PROFILE_TEST_IMAGE") else {
            return;
        };
        let bytes = std::fs::read(path).unwrap();
        let mut image = victory_loader::prepare(&bytes).unwrap();
        prepare_fsr(&mut image, FsrPreset::Performance, FsrOutput::P1080).unwrap();
        assert_eq!(
            &field_slice(&mut image, OUTPUT_RVA, OUTPUT_SITE.len()).unwrap()[..],
            &output_code(1920, 1080)[..]
        );
        assert_eq!(
            &field_slice(&mut image, POOL_CHECK_RVA, 8).unwrap()[..],
            &pool_check_code()[..]
        );
    }

    #[test]
    fn fsr_presets_leave_the_stock_scanout_and_settings_viewport() {
        let Some(path) = std::env::var_os("VICTORY_DISPLAY_PROFILE_TEST_IMAGE") else {
            return;
        };
        let bytes = std::fs::read(path).unwrap();
        for (preset, size) in [
            (FsrPreset::Quality, [2560, 1440]),
            (FsrPreset::Balanced, [2258, 1270]),
            (FsrPreset::Performance, [1920, 1080]),
        ] {
            let mut image = victory_loader::prepare(&bytes).unwrap();
            let scanout = *field::<5>(&mut image, 0x0247_ad4a).unwrap();
            let settings = *field::<8>(&mut image, 0x0580_48d4).unwrap();
            prepare_fsr(&mut image, preset, FsrOutput::P4k).unwrap();
            assert_eq!(*field::<16>(&mut image, SDR_MODE).unwrap(), STOCK_SDR_MODE);
            assert_eq!(*field::<5>(&mut image, 0x0247_ad4a).unwrap(), scanout);
            assert_eq!(*field::<8>(&mut image, 0x0580_48d4).unwrap(), settings);
            assert_eq!(
                *field::<4>(&mut image, 0x007e_9422).unwrap(),
                7u32.to_le_bytes()
            );
            assert_eq!(
                *field::<4>(&mut image, 0x028e_f69b).unwrap(),
                u32::from(preset.mode()).to_le_bytes()
            );
            assert_eq!(preset.render_size(FsrOutput::P4k), size);
            let disp = i32::from_le_bytes(*field::<4>(&mut image, 0x028e_f6b6).unwrap());
            let reference = 0x028e_f6ba_u32.wrapping_add_signed(disp);
            let scale = f32::from_le_bytes(*field::<4>(&mut image, reference).unwrap());
            assert_eq!([3840.0, 2160.0].map(|w| (w * scale) as u32), size);
        }
    }
}
