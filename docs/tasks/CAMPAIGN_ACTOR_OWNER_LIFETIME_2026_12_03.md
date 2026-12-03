# Actor-Batch: Lebensdauer von Root und Registry

## Ziel, Ursache und Umfang
Der Actor-Checkpoint-Batch behandelt eingeschifftes Personal als voruebergehend unregistrierte, aber vom Root bekannte Actors. Ein lediglich zur Loeschung vorgemerkter Root oder eine vorgemerkte Registry ist bis zur Framegrenze noch instance-valid. Export, Prepare und anschliessendes Validate muessen dennoch scheitern, statt Actors aus einem endenden Besitzerverbund zu publizieren. Die Simulation bleibt Gameplay-Wahrheit; UI, Gefechts- und Active-Save-Guards bleiben unveraendert.

## Abnahme und Grenzen
Mit echten Root-, Registry- und Actorobjekten werden jeweils Root und Registry vor Capture/Prepare und zwischen Prepare und Commit per queue_free zur Loeschung vorgemerkt. Der Batch muss ablehnen und vorhandene Actors unveraendert lassen. Keine Aussage ueber vollstaendige Kampf-, Wellen- oder Munitionspersistenz; siehe `BLANKENSTEIN_GEFECHTS_SAVE_FOLGEAUFTRAG_2026_12_03.md`.

## Nachweis
Die Actor-/Root-Bindungsdateien vor dem neuen Schnitt sind identisch zu `origin/main` 7e35ff960. Vor Fix 15 / 2, danach 21 / 0 mit Negativfaellen fuer Capture, Prepare und Commit; jeweils keine Engine-/Scriptfehler, Warnungen oder ObjectDB-Reste. Rot `%TEMP%/sb_actor_owner_red_30c31efa318a4a3f86066cc11b567277/run.log`; Gruen `%TEMP%/sb_actor_owner_final_693caed621054c6196a15c42e88658d3/run.log`. Testfixtures sind keine natuerliche Spielerroute.
