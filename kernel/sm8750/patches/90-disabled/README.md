# Parches desactivados al rebasar a Linux 7.3.10 (rama kernel-next)

Se quedan aquí como referencia, con extensión `.disabled` para que `build-kernel.sh`
no los aplique.

## Ya absorbidos por Linux 7.3.10 (o fix equivalente upstream)

- `10-mainline__0016-media-iris-cache-work-mode-after-computing-it-in-iris_set_stage`
- `20-sm8750__0007-ASoC-qcom-audioreach-compute-active-channel-maps`
- `20-sm8750__0049b-drm-msm-a6xx-Honor-perfmode_bw-threshold-on-A8x`
- `20-sm8750__0557-ASoC-codecs-lpass-wsa-macro-switch-to-pm-clock-framework`
- `20-sm8750__0558-ASoC-codecs-lpass-va-macro-switch-to-pm-clock-framework`
- `20-sm8750__0559-ASoC-codecs-lpass-wsa-macro-use-devm-clk-hw-register-for-mclk`
- `20-sm8750__0514-PCI-qcom-honor-iommu-map-cell-count` (fix más nuevo en 7.3.10)
- `20-sm8750__0517-usb-typec-mux-zero-init-sw_devs` (7.3.10 ya inicializa `= { }`)
- `20-sm8750__0618-drm-msm-dp-dont-fail-audio-prepare-when-display-off` (7.3.10 ya hace skip sin error)
- `20-sm8750__0620-usb-typec-nb7vpq904m-set-clientdata-in-probe`
- `20-sm8750__0625-usb-typec-ucsi-leave-the-mux-to-the-altmode-driver`
- `20-sm8750__1031-ASoC-codecs-lpass-tx-macro-switch-to-pm-clock-framework`
- `20-sm8750__1111-scsi-ufs-core-fix-clock-scaling-device-command-deadlock`
- `20-sm8750__1133-drm-msm-fix-vm_bo-use-after-free-in-with_vm_locks`
- `20-sm8750__1134-drm-msm-a6xx-fix-secondary-rail-vote-in-arc-votes`
- `20-sm8750__1136-wifi-ath12k-signal-regd-update-completion-when-reg-event-is-dropped`
- `20-sm8750__1137-wifi-ath12k-set-dtim-policy-to-stick-mode-for-station-interface`
- `20-sm8750__2112-ASoC-codecs-lpass-rx-macro-switch-to-pm-clock-framework`
- `20-sm8750__2113-ASoC-codecs-lpass-tx-rx-macro-check-clk-set-rate-return-value`
- `20-sm8750__2124-drm-msm-a6xx-fix-use-after-free-of-OPP-in-a6xx_pm_resume`
- `20-sm8750__2125-drm-msm-a6xx-check-pm_runtime_resume_and_get-during-resume`
- `25-armada-sleep__0534-serial-qcom-geni-add-force-suspend-resume-to-system-sleep-callbacks` (commit upstream ya en 7.3.10)

## Obsoletos / específicos que no aplican a SM8750

- `20-sm8750__0034-arm64-dts-qcom-sm8750-Add-UART15` — 7.3.10 ya trae `uart15` y `qup_uart15_default` (duplicaba nodos).
- `10-mainline__0005-Bluetooth-btrtl-Add-the-support-for-RTL8733BU` — `btusb.c` se dividió en 7.3; RTL8733BU no es el BT de SM8750 (WCN7860 va por qca).

## Sustituidos por versiones rebasadas desde Armada `kernel-7.3`

- `0028-drm-panel-Add-panel-driver-for-Chipone-ICNA35XX-base`
- `0073-ASoC-wcd939x-add-HPH-PCM-HiFi-mode` (hunhunks HPH_L/R adaptados al API port_config de 7.3.10)
- `0082-arm64-dts-qcom-dpu-lutdma-reg` (desde 0070 de Armada)
- `0052-pmdomain-qcom-rpmhpd-presync-floor-gmu-rails` (rebasado; sin `skip_retention_level`)
- `2601`/`2602` audio (hunks mínimos adaptados a `sc8280xp.c` / `soundwire/qcom.c` de 7.3.10)
