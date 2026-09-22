# The About panel's background clip

`AboutBackground.mp4` is what plays behind the About panel. It is not the file as it was supplied: it is cropped, blurred, stripped of its sound and re-encoded, and this is the command that does it.

```bash
ffmpeg -i <source> \
  -an -map_metadata -1 \
  -vf "crop=1012:1080,gblur=sigma=14,scale=760:810" \
  -c:v hevc_videotoolbox -q:v 55 -tag:v hvc1 -movflags +faststart \
  AboutBackground.mp4
```

Each part earns its place. The crop takes the clip to 15:16, which is the panel's own shape, so no pixel ships that `videoGravity = .resizeAspectFill` would throw away. The blur is baked in because a Core Image filter on the layer costs processing for as long as the panel stands open and produces a picture nobody can tell apart from this one. The scale is safe because a blurred image carries no detail finer than its blur, so the panel draws it back up without a visible loss. There is no sound because the player is muted, and the metadata goes because none of it belongs in an app bundle.

A different clip wants `AboutMetrics.backgroundDimming` measured again rather than kept. The figure that stands there is the one at which the brightest pixel of this clip still leaves every weight of white text above WCAG's 4.5:1 for normal text.

The source clip is a 1920x1080 render supplied by phranck. Where it came from and what its licence says is not recorded in this repository. If it needs a credit, that credit goes into `AboutContent.components` and shows up in the panel's own Acknowledgements.
