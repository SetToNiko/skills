// Unity 2021+ (Editor folder). Applies FPS-pack import rules to every FBX that sits next to
// an fps_events.json written by the fps-export-unity skill:
//   Generic rig, compression OFF, resample curves OFF, loop flags, AnimationEvents.
// Events call FpsEvent(string) on the Animator's GameObject -> add FpsAnimEvents to it.
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;

public class FpsAnimPostprocessor : AssetPostprocessor
{
    [System.Serializable] class Ev { public string name; public int frame; public float time; }
    [System.Serializable] class Clip { public string clip; public bool loop; public float length; public Ev[] events; }
    [System.Serializable] class Bundle { public string model; public Clip[] clips; }
    [System.Serializable] class Manifest { public int fps; public Bundle[] bundles; }

    Manifest LoadManifest()
    {
        string p = Path.Combine(Path.GetDirectoryName(assetPath), "fps_events.json");
        return File.Exists(p) ? JsonUtility.FromJson<Manifest>(File.ReadAllText(p)) : null;
    }

    void OnPreprocessModel()
    {
        if (!assetPath.EndsWith(".fbx") || LoadManifest() == null) return;
        var mi = (ModelImporter)assetImporter;
        mi.animationType = ModelImporterAnimationType.Generic;
        mi.animationCompression = ModelImporterAnimationCompression.Off;
        mi.resampleCurves = false;
        mi.importCameras = false;
        mi.importLights = false;
    }

    void OnPreprocessAnimation()
    {
        var m = LoadManifest();
        if (m == null || m.bundles == null) return;
        string file = Path.GetFileNameWithoutExtension(assetPath);          // SK_FP_pistol@reload
        int at = file.IndexOf('@');
        if (at < 0) return;
        string model = file.Substring(0, at), clipName = file.Substring(at + 1);
        var bundle = m.bundles.FirstOrDefault(b => b.model == model);
        var info = bundle?.clips?.FirstOrDefault(c => c.clip == clipName);
        if (info == null) return;

        var mi = (ModelImporter)assetImporter;
        var clips = mi.defaultClipAnimations;
        if (clips.Length == 0) return;
        foreach (var c in clips)
        {
            c.name = clipName;
            c.loopTime = info.loop;
            c.loopPose = false;
            float len = Mathf.Max(info.length, 1e-4f);
            c.events = (info.events ?? new Ev[0]).Select(e => new AnimationEvent
            {
                functionName = "FpsEvent",
                stringParameter = e.name,
                time = Mathf.Clamp01(e.time / len)      // ModelImporter events use normalized time
            }).ToArray();
        }
        mi.clipAnimations = clips;
    }
}
