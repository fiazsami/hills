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

#include "HillsMatrix.h"

#include <math.h>

matrix_float4x4 HillsPerspective(double fovyDegrees, double aspect, double zNear, double zFar)
{
	double radians = fovyDegrees / 2.0 * M_PI / 180.0;
	double sine = sin(radians);
	double deltaZ = zFar - zNear;

	// gluPerspective returns without touching the stack for these, which
	// leaves whatever was there -- the identity, as it was used here.
	if (deltaZ == 0.0 || sine == 0.0 || aspect == 0.0)
		return matrix_identity_float4x4;

	double cotangent = cos(radians) / sine;

	matrix_float4x4 m = {{
		{ (float)(cotangent / aspect), 0.0f, 0.0f, 0.0f },
		{ 0.0f, (float)cotangent, 0.0f, 0.0f },
		{ 0.0f, 0.0f, (float)(-(zFar + zNear) / deltaZ), -1.0f },
		{ 0.0f, 0.0f, (float)(-2.0 * zNear * zFar / deltaZ), 0.0f },
	}};
	return m;
}

// simd_normalize divides by zero for a zero vector; gluLookAt leaves one alone.
static simd_float3 normalizeOrLeave(simd_float3 v)
{
	float length = sqrtf(v.x * v.x + v.y * v.y + v.z * v.z);
	return length == 0.0f ? v : v / length;
}

matrix_float4x4 HillsLookAt(simd_float3 eye, simd_float3 centre, simd_float3 up)
{
	simd_float3 forward = normalizeOrLeave(centre - eye);
	simd_float3 side = normalizeOrLeave(simd_cross(forward, up));
	simd_float3 trueUp = simd_cross(side, forward);

	// The rows of the rotation are the eye-space axes; the last column moves
	// the eye to the origin, which gluLookAt does with a glTranslated.
	matrix_float4x4 m = {{
		{ side.x, trueUp.x, -forward.x, 0.0f },
		{ side.y, trueUp.y, -forward.y, 0.0f },
		{ side.z, trueUp.z, -forward.z, 0.0f },
		{ -simd_dot(side, eye), -simd_dot(trueUp, eye), simd_dot(forward, eye), 1.0f },
	}};
	return m;
}

matrix_float4x4 HillsTerrainModel(float hillsHeight)
{
	// glTranslatef(0, -hillsHeight * 0.5f, 0) then glScalef(100, hillsHeight, 100).
	matrix_float4x4 m = {{
		{ 100.0f, 0.0f, 0.0f, 0.0f },
		{ 0.0f, hillsHeight, 0.0f, 0.0f },
		{ 0.0f, 0.0f, 100.0f, 0.0f },
		{ 0.0f, -hillsHeight * 0.5f, 0.0f, 1.0f },
	}};
	return m;
}

matrix_float4x4 HillsSkyModel(void)
{
	// glTranslatef(0, -5, 0) then glRotatef(270, 1, 0, 0). The rotation is
	// written out because three quarters of a turn has an exact answer and
	// cos(270 degrees) evaluated in floating point is not quite zero: it sends
	// (x, y, z) to (x, z, -y).
	matrix_float4x4 m = {{
		{ 1.0f, 0.0f, 0.0f, 0.0f },
		{ 0.0f, 0.0f, -1.0f, 0.0f },
		{ 0.0f, 1.0f, 0.0f, 0.0f },
		{ 0.0f, -5.0f, 0.0f, 1.0f },
	}};
	return m;
}
