# Plain brand kit and design system

lines of text

## The mark
Three white lines of text and a blue caret on a graphite tile. No text, no outline, no emblem. No pink, red or warm tints anywhere.

- `Plain.icon` is the source of truth (Icon Composer). Light and dark fills are set in it.
- `icon.svg` is the flat copy for READMEs (shown at 80 px). `icon-1024.png` is the App Store icon, no alpha.
- `mark.svg` is the glyph alone in `currentColor` for your own background.
- Clear space equal to the width of the glyph's thickest stroke. Smallest size 16 px.

## Colour
| Role | Value |
|---|---|
| Accent (links, actions) | `#1660e8` light, `#5a9cff` dark |
| Caret (icon caret, focus) | `#3d8bff` |
| Icon tile | `#3a3f47` to `#121418`, top to bottom |
| Ink (text, buttons, bands) | `#16181b` light, `#f3f4f6` dark |
| Secondary text | `#5a6069` light, `#a3a8b0` dark |
| Background | `#ffffff` light, `#0a0b0d` dark |
| Surface | `#f4f5f7` light, `#15171a` dark |
| Hairline | `#e1e4e8` light, `#2a2d32` dark |

Caret blue is the only colour Plain owns. Greys are cool. Never pink, red, brown, beige, purple or teal.

## Type
The system font: `-apple-system, BlinkMacSystemFont, "SF Pro Text", Lato, "Helvetica Neue", Helvetica, Arial, sans-serif`. Scale 34/41 bold, 22/28, 17/24, 15/20, 13/18.

## Space and shape
- Space on the 8 point grid: 4, 8, 12, 16, 24, 32, 48. Side margin 20. Reading column 680.
- Radii: cards 28, grouped lists 20, controls fully round, icon 22 percent.
- Controls are 48 points tall capsules, one height in a row. Focus is a 4 point ring at 30 percent caret.
- Motion is 0.2 s ease and honours reduced motion.

`tokens.css` is the whole design system as CSS variables (colour, type, space, shape, motion). `tools/deploy.sh` copies it to `landing/tokens.css`; edit it here only.

## Syntax colours
Keywords `#1660e8`, strings `#34C759`, numbers `#FF9500`, comments `#8E8E93`, links `#007AFF`. Users can override them in `plain.json`.
