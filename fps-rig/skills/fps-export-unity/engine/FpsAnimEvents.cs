// Put on the GameObject that has the Animator for an SK_FP_<item> bundle.
using UnityEngine;
using UnityEngine.Events;

public class FpsAnimEvents : MonoBehaviour
{
    [System.Serializable] public class FpsEventHandler : UnityEvent<string> { }
    public FpsEventHandler onEvent = new FpsEventHandler();

    // Called by AnimationEvents created by FpsAnimPostprocessor (e.g. "fire", "mag_detach", "release").
    public void FpsEvent(string name) => onEvent.Invoke(name);
}
