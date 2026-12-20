# Trail contact sound mix

The fall uses one authored body-contact and release sound, not a loop or a second footstep. It reuses filtered grit from the project's [credited CC0 boot recordings](../assets/audio/rock_steps/CREDITS.md) and a short procedural low thud. It fires once when a real failed fall crosses its authored shoulder-contact marker (0.49s); a normal step or successfully recovered skid does not fire it. Wet contacts trim the fall effect by 0.7 dB and slightly lower its pitch. The player, weather, music and Master bus levels are otherwise unchanged.

Windows Godot 4.8 / RTX / Dummy audio driver, engine-internal Master capture; not a physical speaker measurement:

| Live action | Master peak | Fall sound |
| --- | ---: | --- |
| Normal center step | −21.05 dBFS | 0 |
| Unrecovered real edge-step fall | −15.58 dBFS | 1 at 0.500s |
| Restart | — | Cleared |

The measured fall was 5.47 dB above the normal step, with headroom. This is a change for this build/balance, not a general target. The authored PCM is 0.478s, −11.80 dBFS peak, and ends at zero. Real speakers and a mix of all simultaneous hazards were not tested here.

References: [Godot audio buses and clipping](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html), [Godot AudioEffectCapture](https://docs.godotengine.org/en/stable/classes/class_audioeffectcapture.html), [Audiokinetic Wwise, event synchronization for movement sounds](https://www.audiokinetic.com/download/documents/WwiseProjectAdventure_en.pdf#page=63).