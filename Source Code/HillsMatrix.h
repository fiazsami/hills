//	Copyright (c) 2026
//
//	Hills is free software; you can redistribute it and/or modify
//	it under the terms of the GNU General Public License as published by
//	the Free Software Foundation; either version 2 of the License, or
//	(at your option) any later version.
//
//	Hills is distributed in the hope that it will be useful,
//	but WITHOUT ANY WARRANTY; without even the implied warranty of
//	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//	GNU General Public License for more details.
//
//	You should have received a copy of the GNU General Public License
//	along with Hills; if not, write to the Free Software
//	Foundation, Inc., 51 Franklin St, Fifth Floor, Boston, MA  02110-1301  USA

// The matrices Hills draws with, computed here instead of by the GL matrix
// stack, so that they can be tested and so that a renderer with no matrix
// stack of its own can use them.
//
// All of them follow OpenGL's conventions: column vectors, a right-handed eye
// space looking down -z, and clip-space depth running from -1 to 1.

#ifndef HILLS_MATRIX_H
#define HILLS_MATRIX_H

#include <simd/simd.h>

#ifdef __cplusplus
extern "C" {
#endif

// What gluPerspective multiplies onto the stack. Takes doubles and narrows at
// the end, as gluPerspective does. A request with no answer -- a zero aspect
// ratio, a zero field of view, or near and far planes that coincide -- yields
// the identity, where gluPerspective would have multiplied by nothing.
matrix_float4x4 HillsPerspective(double fovyDegrees, double aspect, double zNear, double zFar);

// What gluLookAt multiplies onto the stack. A degenerate request -- eye and
// centre coincide, or the view direction is parallel to up -- yields a matrix
// with zeroed axes rather than NaNs, which is also what gluLookAt does.
matrix_float4x4 HillsLookAt(simd_float3 eye, simd_float3 centre, simd_float3 up);

// Places the terrain, which HeightField builds in a unit square centred on the
// origin with heights in [0, 1): 100 units on a side, hillsHeight tall, and
// centred vertically on y = 0.
matrix_float4x4 HillsTerrainModel(float hillsHeight);

// Places the sky dome, which SkyDome builds with z as its vertical axis: stood
// upright on y, and sunk 5 units so its rim sits below the horizon.
matrix_float4x4 HillsSkyModel(void);

#ifdef __cplusplus
}
#endif

#endif
