# Picwise Manual Test Plan

## Test Sets

| Set | Count | Expected |
| --- | ---: | --- |
| Portrait burst | 50 groups | Most burst shots form one or two groups; blurry or closed-eye shots are not best. |
| Landscape same scene | 30 groups | Same scene groups together or into nearby groups. |
| Food and venue | 20 groups | Similar compositions group together; normal exposure ranks above overexposed shots. |
| Mixed album | 20 groups | Different scenes are mostly singles or small groups. |
| Blur and exposure defects | 50 photos | Obvious blur, overexposure, and underexposure do not become keep. |

## Pass Criteria

- 20 photos analyze in 20 seconds or less.
- 50 photos analyze in 60 seconds or less.
- 80 photos analyze in 120 seconds or less.
- No known crash in select, analyze, cancel, override, keep-list flow.
- No photo upload, system photo edit, or system photo deletion occurs.
