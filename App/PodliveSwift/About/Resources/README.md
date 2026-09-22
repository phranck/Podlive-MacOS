# The About panel's background clip

`AboutBackground.mp4` is what plays behind the About panel. It is not the file as it was supplied: it is cropped, blurred, stripped of its sound and re-encoded, and this is the command that does it.

```bash
ffmpeg -i <source> \
  -an -map_metadata -1 \
  -vf "crop=1040:1080,hue=s=0,gblur=sigma=8" \
  -c:v hevc_videotoolbox -q:v 55 -tag:v hvc1 -movflags +faststart \
  AboutBackground.mp4
```

Each part earns its place. The crop takes the clip to 1040 by 1080, which is the panel's own 520 by 540 at the two-times scale a Retina display draws it, so no pixel ships that `videoGravity = .resizeAspectFill` would throw away and none is invented either. The colour comes out because the panel is a grey surface behind white text and a colour cast in the picture fights that. The blur is baked in for the same reason the grey is: a Core Image filter on the layer costs processing for as long as the panel stands open and produces a picture nobody can tell apart from this one. There is no sound because the player is muted, and the metadata goes because none of it belongs in an app bundle.

Taking the colour out changes the contrast figures below by less than a tenth, because `hue=s=0` keeps each pixel's luminance and only drops its colour.

A different clip, and a different blur on the same clip, both want `AboutMetrics.backgroundDimming` measured again rather than kept. The figure that stands there is the one at which the brightest pixel of this clip still leaves every weight of white text above WCAG's 4.5:1 for normal text, and softening the blur raises that brightest pixel: sigma 14 needed 0.55, sigma 8 needs 0.42, because a sharper highlight is a brighter one.

Where the panel's size changes, the crop changes with it. Two times the window size is the number to put in `crop`.

The source clip is a 1920x1080 render supplied by phranck. Where it came from and what its licence says is not recorded in this repository. If it needs a credit, that credit goes into `AboutContent.components` and shows up in the panel's own Acknowledgements.
