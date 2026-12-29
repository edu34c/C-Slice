package shaders;

import flixel.system.FlxAssets.FlxShader;
import flixel.util.FlxColor;
import flixel.FlxSprite;
import flixel.math.FlxAngle;
import flixel.graphics.frames.FlxFrame;
import openfl.display.BitmapData;

/*
  A screenspace version of the DropShadowShader.. currently the only way to use this effect with
  FlxAnimate :(
 */
class DropShadowScreenspace extends DropShadowShader
{
  /*
    The current zoom of the camera. Needed to figure out how much to multiply the drop shadow size.
   */
  public var curZoom(default, set):Float;

  function set_curZoom(val:Float):Float
  {
    curZoom = val;
    zoom.value = [val];
    return val;
  }

  @:glFragmentSource('
      #pragma header

      // This shader aims to mostly recreate how Adobe Animate/Flash handles drop shadows, but its main use here is for rim lighting.

      // this shader also includes a recreation of the Animate/Flash "Adjust Color" filter,
      // which was kindly provided and written by Rozebud https://github.com/ThatRozebudDude ( thank u rozebud :) )
      // Adapted from Andrey-Postelzhuks shader found here: https://forum.unity.com/threads/hue-saturation-brightness-contrast-shader.260649/
      // Hue rotation stuff is from here: https://www.w3.org/TR/filter-effects/#feColorMatrixElement

      // equals (frame.left, frame.top, frame.right, frame.bottom)
      uniform vec4 uFrameBounds;

      uniform vec2 shadowDirection;
      uniform float dist;
      uniform float str;
      uniform float thr;

      // Hue and shadow direction are precomputed when their settings change.
      uniform float hueCos;
      uniform float hueSin;

      uniform sampler2D altMask;
      uniform bool useMask;
      uniform float thr2;

      uniform vec3 dropColor;

      uniform float hue;
      uniform float saturation;
      uniform float brightness;
      uniform float contrast;

      uniform float zoom;

      uniform float AA_STAGES;

      const vec3 grayscaleValues = vec3(0.3098039215686275, 0.607843137254902, 0.0823529411764706);
		  const float e = 2.718281828459045;

		  vec3 applyHueRotate(vec3 aColor){
        mat3 m1 = mat3(0.213, 0.213, 0.213, 0.715, 0.715, 0.715, 0.072, 0.072, 0.072);
        mat3 m2 = mat3(0.787, -0.213, -0.213, -0.715, 0.285, -0.715, -0.072, -0.072, 0.928);
        mat3 m3 = mat3(-0.213, 0.143, -0.787, -0.715, 0.140, 0.715, 0.928, -0.283, 0.072);
        mat3 m = m1 + hueCos * m2 + hueSin * m3;
        return m * aColor;
      }

		  vec3 applySaturation(vec3 aColor, float value){
			  if(value > 0.0){ value = value * 3.0; }
			  value = (1.0 + (value / 100.0));
			  vec3 grayscale = vec3(dot(aColor, grayscaleValues));
        return clamp(mix(grayscale, aColor, value), 0.0, 1.0);
		  }

		  vec3 applyContrast(vec3 aColor, float value){
			  value = (1.0 + (value / 100.0));
			  if(value > 1.0){
				  value = (((0.00852259 * pow(e, 4.76454 * (value - 1.0))) * 1.01) - 0.0086078159) * 10.0; //Just roll with it...
				  value += 1.0;
			  }
        return clamp((aColor - 0.25) * value + 0.25, 0.0, 1.0);
		  }

      vec3 applyHSBCEffect(vec3 color){

			  //Brightness
			  color = color + ((brightness) / 255.0);

			  //Hue
			  color = applyHueRotate(color);

			  //Contrast
			  color = applyContrast(color, contrast);

			  //Saturation
        color = applySaturation(color, saturation);

        return color;
      }

      vec2 hash22(vec2 p) {
        vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.xx + p3.yz) * p3.zy);
      }

      float intensityFromColor(vec4 col, vec2 fragCoord, float curThreshold, bool useMask) {
        if(col.a == 0.0){
          return 0.0;
        }
        float maskIntensity = 0.0;
        if(useMask == true){
          maskIntensity = texture2D(altMask, fragCoord).b;
        }
        float intensity = dot(col.rgb, vec3(0.3098, 0.6078, 0.0823));
        intensity = maskIntensity > 0.0 ? float(intensity > thr2) : float(intensity > thr);
        return intensity;
      }

      float intensityPass(vec2 fragCoord, float curThreshold, bool useMask) {
        vec2 halfTexel = 0.5 / openfl_TextureSize.xy;
        vec2 minCoord = uFrameBounds.xy + halfTexel;
        vec2 maxCoord = max(uFrameBounds.zw - halfTexel, minCoord);
        vec2 sampleCoord = clamp(fragCoord, minCoord, maxCoord);
        vec4 col = texture2D(bitmap, sampleCoord);
        return intensityFromColor(col, sampleCoord, curThreshold, useMask);
      }

      float antialias(vec2 fragCoord, float curThreshold, bool useMask, vec4 baseCol) {

        // In GLSL 100, we need to use constant loop bounds
        // Well assume a reasonable maximum for AA_STAGES and use a fixed loop
        // The actual number of iterations will be controlled by a condition inside
        const int MAX_AA = 8; // This should be large enough for most uses

        float AA_TOTAL_PASSES = AA_STAGES * AA_STAGES + 1.0;
        const float AA_JITTER = 0.5;

        // Run the shader multiple times with a random subpixel offset each time and average the results
        float color = intensityFromColor(baseCol, fragCoord, curThreshold, useMask);
        for (int x = 0; x < MAX_AA; x++) {
          if (float(x) >= AA_STAGES) {
            break;
          }

          for (int y = 0; y < MAX_AA; y++) {
            if (float(y) >= AA_STAGES) {
              break;
            }

            vec2 offset = AA_JITTER * (2.0 * hash22(vec2(float(x), float(y))) - 1.0) / openfl_TextureSize.xy;
            color += intensityPass(fragCoord + offset, curThreshold, useMask);
          }
        }

        return color / AA_TOTAL_PASSES;
      }

      vec3 createDropShadow(vec3 col, float curThreshold, bool useMask, vec4 baseCol) {

        // essentially a mask so that areas under the threshold dont show the rimlight (mainly the outlines)
        float intensity = antialias(openfl_TextureCoordv, curThreshold, useMask, baseCol);

        // the distance the dropshadow moves needs to be correctly scaled based on the texture size
        vec2 imageRatio = vec2(1.0/openfl_TextureSize.x, 1.0/openfl_TextureSize.y);

        // check the pixel in the direction and distance specified
        vec2 checkedPixel = openfl_TextureCoordv + vec2((dist * zoom) * shadowDirection.x * imageRatio.x, -(dist * zoom) * shadowDirection.y * imageRatio.y);

        // multiplier for the intensity of the drop shadow
        float dropShadowAmount = 0.0;

        dropShadowAmount = texture2D(bitmap, checkedPixel).a;

        // add the dropshadow color  based on the amount, strength, and intensity
        col.rgb += dropColor.rgb * ((1.0 - (dropShadowAmount * str))*intensity);

        return col;
      }

      void main()
      {
        vec4 col = texture2D(bitmap, openfl_TextureCoordv);
        if (col.a == 0.0) {
          gl_FragColor = vec4(0.0);
          return;
        }
        vec3 unpremultipliedColor = col.rgb / col.a;

        vec3 outColor = applyHSBCEffect(unpremultipliedColor);

        outColor = createDropShadow(outColor, thr, useMask, col);

        gl_FragColor = vec4(outColor.rgb * col.a, col.a);
      }

    ')
  override public function new()
  {
    super();

    angle = 90;
    strength = 1;
    distance = 15;
    threshold = 0.1;

    baseHue = 0;
    baseSaturation = 0;
    baseBrightness = 0;
    baseContrast = 0;

    useAltMask = false;

    color = 0xFFDFEF3C;

    antialiasAmt = 2;

    curZoom = 1;

    updateShadowDirection();
  }
}
