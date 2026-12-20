"""The shared backbone for upshot's two on-device nets.

A tiny feature pyramid: MobileNetV2-style inverted residuals down
to stride 16, then lateral-and-upsample fusion back to stride 2,
where both task heads attach (docs/TRAINING.md, tasks A and B).
Convolution-only — no attention, no exotic ops — so the graph
converts to LiteRT cleanly and quantizes without surprises.

``width`` is the device-fit dial: the on-device performance probe
picks between model variants, never thresholds.
"""

from __future__ import annotations

import torch
import torch.nn.functional as F
from torch import nn


class ConvBnAct(nn.Module):
    """3×3 or 1×1 conv → batchnorm → ReLU6."""

    def __init__(self, cin: int, cout: int, kernel: int = 3, stride: int = 1):
        super().__init__()
        self.block = nn.Sequential(
            nn.Conv2d(cin, cout, kernel, stride, kernel // 2, bias=False),
            nn.BatchNorm2d(cout),
            nn.ReLU6(inplace=True),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return self.block(x)


class InvertedResidual(nn.Module):
    """MobileNetV2 block: 1×1 expand, 3×3 depthwise, 1×1 project;
    residual when shape-preserving."""

    def __init__(self, cin: int, cout: int, stride: int = 1, expand: int = 4):
        super().__init__()
        hidden = cin * expand
        self.use_residual = stride == 1 and cin == cout
        layers: list[nn.Module] = []
        if expand != 1:
            layers += [
                nn.Conv2d(cin, hidden, 1, bias=False),
                nn.BatchNorm2d(hidden),
                nn.ReLU6(inplace=True),
            ]
        layers += [
            nn.Conv2d(hidden, hidden, 3, stride, 1, groups=hidden, bias=False),
            nn.BatchNorm2d(hidden),
            nn.ReLU6(inplace=True),
            nn.Conv2d(hidden, cout, 1, bias=False),
            nn.BatchNorm2d(cout),
        ]
        self.block = nn.Sequential(*layers)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        out = self.block(x)
        if self.use_residual:
            out = out + x
        return out


class TinyFpn(nn.Module):
    """Stride-2 feature pyramid.

    The stem halves to stride 2, blocks run down to stride 16, then
    three lateral-and-upsample fusions return to stride 2. The
    stride-2 pathway stays thin (the stem's channels, 1×1 fusion
    only): the compute lives at low resolution, and the task heads'
    3×3 does the mixing at stride 2.

    Why stride 2 and not the CenterNet-standard 4 (decided
    2026-12-20): holes are 8–13 px by the recognition contract, so
    touching holes sit 8–13 px apart — 2–3 cells at stride 4, which
    forces near-one-hot Gaussian targets to keep the peaks
    separable; at stride 2 the spacing is 4–6 cells and σ ≈ hole
    radius trains comfortably. Costs ~30–40% more FLOPs than a
    stride-4 head, absorbed by the width dial on weak devices.

    Fully convolutional: any size divisible by 16 works (the arrow
    net exploits this — recognition resolution is 512 or ~1024
    depending on the face, and the hole's pixel size varies with
    it).
    """

    def __init__(self, width: float = 1.0):
        super().__init__()

        def ch(c: int) -> int:
            return max(8, round(c * width))

        stem_c = ch(24)
        c4, c8, c16 = ch(40), ch(80), ch(160)
        self.out_channels = stem_c

        self.stem = ConvBnAct(3, stem_c, kernel=3, stride=2)
        self.to_s4 = InvertedResidual(stem_c, c4, stride=2)
        self.to_s8 = InvertedResidual(c4, c8, stride=2)
        self.s8_blocks = nn.Sequential(InvertedResidual(c8, c8))
        self.to_s16 = InvertedResidual(c8, c16, stride=2)
        self.s16_blocks = nn.Sequential(InvertedResidual(c16, c16))
        # 1×1 fusion reduces — the task heads' 3×3 does the mixing.
        self.reduce16 = nn.Conv2d(c16, c8, 1, bias=False)
        self.reduce8 = nn.Conv2d(c8, c4, 1, bias=False)
        self.reduce4 = nn.Conv2d(c4, stem_c, 1, bias=False)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        stem = self.stem(x)  # B × stem_c × H/2 × W/2
        s4 = self.to_s4(stem)  # B × c4 × H/4 × W/4
        s8 = self.s8_blocks(self.to_s8(s4))  # B × c8 × H/8 × W/8
        s16 = self.s16_blocks(self.to_s16(s8))  # B × c16 × H/16 × W/16
        up16 = F.interpolate(
            self.reduce16(s16), scale_factor=2, mode="nearest"
        )
        p8 = s8 + up16
        up8 = F.interpolate(self.reduce8(p8), scale_factor=2, mode="nearest")
        p4 = s4 + up8
        up4 = F.interpolate(self.reduce4(p4), scale_factor=2, mode="nearest")
        return stem + up4
