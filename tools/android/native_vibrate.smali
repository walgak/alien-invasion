.method private final vibrate(II)V
    .locals 4
    .param p1, "durationMs"    # I
    .param p2, "amplitude"    # I

    # Space Warp: a zero-duration request must stop the currently playing event.
    # Cancellation is synchronous and uses the same service as positive pulses.
    :try_start_cancel
    if-gtz p1, :positive_duration
    invoke-direct {p0}, Lorg/godotengine/godot/nativeapi/GodotNativeBridge;->getVibratorService()Landroid/os/Vibrator;
    move-result-object v0
    if-eqz v0, :done
    invoke-virtual {v0}, Landroid/os/Vibrator;->cancel()V
    goto :done
    :try_end_cancel
    .catch Ljava/lang/SecurityException; {:try_start_cancel .. :try_end_cancel} :security_exception

    :positive_duration
    iget-object v0, p0, Lorg/godotengine/godot/nativeapi/GodotNativeBridge;->godot:Lorg/godotengine/godot/Godot;
    const-string v1, "VIBRATE"
    invoke-virtual {v0, v1}, Lorg/godotengine/godot/Godot;->requestPermission(Ljava/lang/String;)Z
    move-result v0
    if-eqz v0, :done

    :try_start_pulse
    invoke-direct {p0}, Lorg/godotengine/godot/nativeapi/GodotNativeBridge;->getVibratorService()Landroid/os/Vibrator;
    move-result-object v0
    if-eqz v0, :done
    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I
    const/16 v2, 0x1a
    if-lt v1, v2, :legacy_pulse
    if-gtz p2, :known_amplitude
    const/4 p2, -0x1
    :known_amplitude
    const/16 v1, 0xff
    if-le p2, v1, :amplitude_bounded
    move p2, v1
    :amplitude_bounded
    int-to-long v1, p1
    invoke-static {v1, v2, p2}, Landroid/os/VibrationEffect;->createOneShot(JI)Landroid/os/VibrationEffect;
    move-result-object v1
    invoke-virtual {v0, v1}, Landroid/os/Vibrator;->vibrate(Landroid/os/VibrationEffect;)V
    goto :done

    :legacy_pulse
    int-to-long v1, p1
    invoke-virtual {v0, v1, v2}, Landroid/os/Vibrator;->vibrate(J)V
    :try_end_pulse
    .catch Ljava/lang/SecurityException; {:try_start_pulse .. :try_end_pulse} :security_exception
    goto :done

    :security_exception
    move-exception v0
    sget-object v1, Lorg/godotengine/godot/nativeapi/GodotNativeBridge;->TAG:Ljava/lang/String;
    const-string v2, "VIBRATE permission unavailable; skipping haptics."
    invoke-static {v1, v2}, Landroid/util/Log;->w(Ljava/lang/String;Ljava/lang/String;)I
    :done
    return-void
.end method
