package shaders;

import flixel.system.FlxAssets.FlxShader;
import flixel.graphics.frames.FlxFrame;
import openfl.display.BitmapData;
import openfl.display.ShaderParameter;
import openfl.display.ShaderParameterType;
import openfl.utils.Assets;
import flixel.util.FlxColor;

typedef Light =
{
	var position:Array<Float>;
	var color:Array<Float>;
	var radius:Float;
}

class RainShader extends FlxShader
{
	@:glVertexHeader('
		  // normalized screen coord
		  //   (0, 0) is the top left of the window
		  //   (1, 1) is the bottom right of the window
		  varying vec2 screenCoord;
	  ', true)
	@:glVertexBody('
		  screenCoord = vec2(
			  openfl_TextureCoord.x > 0.0 ? 1.0 : 0.0,
			  openfl_TextureCoord.y > 0.0 ? 1.0 : 0.0
		  );
	  ')
	@:glFragmentHeader('
	// normalized screen coord
	//   (0, 0) is the top left of the window
	//   (1, 1) is the bottom right of the window
	varying vec2 screenCoord;

	// equals (FlxG.width, FlxG.height)
	uniform vec2 uScreenResolution;

	// equals (camera.viewLeft, camera.viewTop, camera.viewRight, camera.viewBottom)
	uniform vec4 uCameraBounds;

	// equals (frame.left, frame.top, frame.right, frame.bottom)
	uniform vec4 uFrameBounds;

	// screen coord -> world coord conversion
	// returns world coord in px
	vec2 screenToWorld(vec2 screenCoord) {
		float left = uCameraBounds.x;
		float top = uCameraBounds.y;
		float right = uCameraBounds.z;
		float bottom = uCameraBounds.w;
		vec2 scale = vec2(right - left, bottom - top);
		vec2 offset = vec2(left, top);
		return screenCoord * scale + offset;
	}

	// world coord -> screen coord conversion
	// returns normalized screen coord
	vec2 worldToScreen(vec2 worldCoord) {
		float left = uCameraBounds.x;
		float top = uCameraBounds.y;
		float right = uCameraBounds.z;
		float bottom = uCameraBounds.w;
		vec2 scale = vec2(right - left, bottom - top);
		vec2 offset = vec2(left, top);
		return (worldCoord - offset) / scale;
	}

	// screen coord -> frame coord conversion
	// returns normalized frame coord
	vec2 screenToFrame(vec2 screenCoord) {
		float left = uFrameBounds.x;
		float top = uFrameBounds.y;
		float right = uFrameBounds.z;
		float bottom = uFrameBounds.w;
		float width = right - left;
		float height = bottom - top;

		float clampedX = clamp(screenCoord.x, left, right);
		float clampedY = clamp(screenCoord.y, top, bottom);

		return vec2(
			(clampedX - left) / (width),
			(clampedY - top) / (height)
		);
	}

	// internally used to get the maximum `openfl_TextureCoordv`
	vec2 bitmapCoordScale() {
		vec2 scale = vec2(1.0);
		if (abs(screenCoord.x) > 0.00001)
			scale.x = openfl_TextureCoordv.x / screenCoord.x;
		if (abs(screenCoord.y) > 0.00001)
			scale.y = openfl_TextureCoordv.y / screenCoord.y;
		return scale;
	}

	// internally used to compute bitmap coord
	vec2 screenToBitmap(vec2 screenCoord) {
		return screenCoord * bitmapCoordScale();
	}

	// samples the frame buffer using a screen coord
	vec4 sampleBitmapScreen(vec2 screenCoord) {
		return texture2D(bitmap, screenToBitmap(screenCoord));
	}

	// samples the frame buffer using a world coord
	vec4 sampleBitmapWorld(vec2 worldCoord) {
		return sampleBitmapScreen(worldToScreen(worldCoord));
	}
	  ', true)

	@:glFragmentSource("
	#pragma header




	struct Light {
		vec2 position;
		vec3 color;
		float radius;
	};
	
	// prevent auto field generation
	#define UNIFORM uniform
	
	uniform float uScale;
	uniform float uIntensity;
	uniform float uTime;
	uniform float uPuddleY;
	uniform float uPuddleScaleY;
	uniform sampler2D uBlurredScreen;
	uniform sampler2D uMask;
	uniform sampler2D uLightMap;
	uniform int numLights;
	
	uniform bool uSpriteMode;
	
	uniform vec3 uRainColor;
	
	const int MAX_LIGHTS = 8;
	UNIFORM Light lights[MAX_LIGHTS];
	
	float rand(vec2 a) {
		// Arithmetic hash avoids the per-pixel sin() cost of the classic sine hash.
		// Keep the original coordinate wrapping so the procedural field stays bounded.
		vec2 p = mod(a, vec2(1000.0));
		vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
		p3 += dot(p3, p3.yzx + 33.33);
		return fract((p3.x + p3.y) * p3.z);
	}
	
	float ease(float t) {
		return t * t * (3.0 - 2.0 * t);
	}
	
	float rainDist(vec2 p, float scale, float intensity) {
		// scale everything
		p *= 0.1;
		// sheer
		p.x += p.y * 0.1;
		// scroll
		p.y -= uTime * 500.0 / scale;
		// expand Y
		p.y *= 0.03;
		float ix = floor(p.x);
		// shift Y
		p.y += mod(ix, 2.0) * 0.5 + (rand(vec2(ix)) - 0.5) * 0.3;
		float iy = floor(p.y);
		vec2 index = vec2(ix, iy);
		// mod
		p -= index;
		// shift X
		p.x += (rand(index.yx) * 2.0 - 1.0) * 0.35;
		// distance
		vec2 a = abs(p - 0.5);
		float res = max(a.x * 0.8, a.y * 0.5) - 0.1;
		// decimate
		bool empty = rand(index) < mix(1.0, 0.1, intensity);
		return empty ? 1.0 : res;
	}
	
	float rippleHeight(vec2 p, vec2 pos, float age, float size, float modSize, float thickness) {
		float strength = 1.0 - exp(-(1.0 - age) * 1.0);
		float h = max(0.0, 1.0 - abs(length(mod(p - pos + modSize * 0.5, vec2(modSize)) - modSize * 0.5) - size * age) / thickness);
		h = h * h * (3.0 - 2.0 * h); // smoothstep
		return h * strength;
	}
	
	vec2 puddleDisplace(vec2 p, float intensity) {
		vec2 res = vec2(0);
	
		const int numRipples = 30;
		const float rippleLife = 0.8;
		const float rippleSize = 100.0;
		const float rippleMod = rippleSize * 2.0;
		for (int i = 0; i < numRipples; i++) {
			float shift = float(i) / float(numRipples);
			float rippleNumber = uTime / rippleLife + shift;
			float rippleId = floor(rippleNumber);
			rippleId = rand(vec2(rippleId, i));
			float x = rand(vec2(rippleId, rippleId + 1.0)) * rippleMod;
			float y = rand(vec2(rippleId + 2.0, rippleId + 3.0)) * rippleMod;
			vec2 pos = vec2(x, y);
			float age = fract(rippleNumber);
			float thickness = 4.0;
			float eps = 1.0;
			vec2 pScale = vec2(1, 1.0 / uPuddleScaleY);
			float hc = rippleHeight(p * pScale, pos, age, rippleSize, rippleMod, thickness);
			float hx = rippleHeight((p + vec2(eps, 0)) * pScale, pos, age, rippleSize, rippleMod, thickness);
			float hy = rippleHeight((p + vec2(0, eps)) * pScale, pos, age, rippleSize, rippleMod, thickness);
			vec2 normal = (vec2(hx, hy) - hc) / eps;
			res += normal * 20.0;
		}
		return res;
	}
	
	vec3 lightUp(vec2 p) {
		vec3 res = vec3(0);
		for (int i = 0; i < MAX_LIGHTS; i++) {
			if (i >= numLights) {
				break;
			}
			vec2 lp = lights[i].position;
			vec3 lc = lights[i].color;
			float lr = lights[i].radius;
			float w = max(0.0, 1.0 - length(lp - p) / lr);
			res += ease(w) * lc;
		}
		return res;
	}
	
	vec2 worldToBackground(vec2 worldCoord) {
		// this should work as long as the background sprite is placed at the origin without scaling
		return worldCoord / uScreenResolution;
	}
	
	void main() {
	
		vec2 wpos = screenToWorld(screenCoord);
		if (uSpriteMode) wpos = screenToWorld(screenToFrame(openfl_TextureCoordv));
		vec2 origWpos = wpos;
		float intensity = uIntensity;

		// The camera rain filter can remain attached while Darnell's rain fades in.
		// At exactly zero intensity, skip all procedural noise and pass the source through.
		// Keep sprite mode on its original path because its UV remapping is different.
		if (intensity <= 0.0 && !uSpriteMode) {
			gl_FragColor = sampleBitmapScreen(screenCoord);
			return;
		}
	
		vec3 add = vec3(0);
		float rainSum = 0.0;
	
		// Keep the original layer order and accumulation, but make the four
		// constant scales explicit so mobile GLSL compilers can avoid dynamic
		// array indexing and loop-control work.
		float r = rainDist(wpos / uScale, 1.0, intensity);
		if (r < 0.0) {
			float v = (1.0 - exp(r * 5.0)) * 2.0;
			wpos.x += v * 10.0 * uScale;
			wpos.y -= v * 2.0 * uScale;
			add += vec3(0.1, 0.15, 0.2) * v;
			rainSum += (1.0 - rainSum) * 0.75;
		}

		r = rainDist(wpos * 1.8 / uScale + 500.0, 1.8, intensity);
		if (r < 0.0) {
			float v = (1.0 - exp(r * 5.0)) / 1.8 * 2.0;
			wpos.x += v * 10.0 * uScale;
			wpos.y -= v * 2.0 * uScale;
			add += vec3(0.1, 0.15, 0.2) * v;
			rainSum += (1.0 - rainSum) * 0.75;
		}

		r = rainDist(wpos * 2.6 / uScale + 1000.0, 2.6, intensity);
		if (r < 0.0) {
			float v = (1.0 - exp(r * 5.0)) / 2.6 * 2.0;
			wpos.x += v * 10.0 * uScale;
			wpos.y -= v * 2.0 * uScale;
			add += vec3(0.1, 0.15, 0.2) * v;
			rainSum += (1.0 - rainSum) * 0.75;
		}

		r = rainDist(wpos * 4.8 / uScale + 1500.0, 4.8, intensity);
		if (r < 0.0) {
			float v = (1.0 - exp(r * 5.0)) / 4.8 * 2.0;
			wpos.x += v * 10.0 * uScale;
			wpos.y -= v * 2.0 * uScale;
			add += vec3(0.1, 0.15, 0.2) * v;
			rainSum += (1.0 - rainSum) * 0.75;
		}
	
	
		//vec3 light = (texture2D(uLightMap, screenCoord).xyz + lightUp(wpos)) * intensity;
	
		vec4 sourceSample;
		if (uSpriteMode) {
			vec2 rwpos = worldToScreen(wpos - origWpos);
			sourceSample = flixel_texture2D(bitmap, openfl_TextureCoordv + rwpos);
		} else {
			sourceSample = sampleBitmapWorld(wpos);
		}
		vec3 color = sourceSample.xyz;
		float alpha = sourceSample.w;
	
		/*
		bool isPuddle = texture2D(uMask, screenCoord).x > 0.5;
		if (isPuddle) {
			vec2 wpos2 = vec2(wpos.x, uPuddleY - (wpos.y - uPuddleY) / uPuddleScaleY);
			wpos2 += puddleDisplace(wpos / uScale, intensity) * uScale;
			vec3 reflection = texture2D(uBlurredScreen, worldToScreen(wpos2)).xyz * 0.3 + 0.3;
			float reflectionRatio = 1.0;
			color = reflection;
		}
		*/
	
		color += add;
		color = mix(color, uRainColor, 0.1 * rainSum);
	
		// vec3 fog = light * (0.5 + rainSum * 0.5);
		// color = color / (1.0 + fog) + fog;
	
		gl_FragColor = vec4(color, alpha);
	}
	
		")

	static final MAX_LIGHTS:Int = 8;

	public var lights:Array<
	{
		position:ShaderParameter<Float>,
		color:ShaderParameter<Float>,
		radius:ShaderParameter<Float>,
	}>;

	public var time(default, set):Float = 1;

	function set_time(value:Float):Float
	{
		this.uTime.value[0] = value;
		return time = value;
	}

	// The scale of the rain depends on the world coordinate system, so higher resolution makes
	// the raindrops smaller. This parameter can be used to adjust the total scale of the scene.
	// The size of the raindrops is proportional to the value of this parameter.
	public var scale(default, set):Float = 1;

	function set_scale(value:Float):Float
	{
		this.uScale.value[0] = value;
		return scale = value;
	}

	public var spriteMode(default, set):Bool = false;

	function set_spriteMode(value:Bool):Bool
	{
		this.uSpriteMode.value[0] = value;
		return spriteMode = value;
	}

	// The intensity of the rain. Zero means no rain and one means the maximum amount of rain.
	public var intensity(default, set):Float = 0.5;

	function set_intensity(value:Float):Float
	{
		this.uIntensity.value[0] = value;
		return intensity = value;
	}

	// the y coord of the puddle, used to mirror things
	public var puddleY(default, set):Float = 0;

	function set_puddleY(value:Float):Float
	{
		this.uPuddleY.value[0] = value;
		return puddleY = value;
	}

	// the y scale of the puddle, the less this value the more the puddle effects squished
	public var puddleScaleY(default, set):Float = 0;

	function set_puddleScaleY(value:Float):Float
	{
		this.uPuddleScaleY.value[0] = value;
		return puddleScaleY = value;
	}

	public var blurredScreen(default, set):BitmapData;

	function set_blurredScreen(value:BitmapData):BitmapData
	{
		this.uBlurredScreen.input = value;
		return blurredScreen = value;
	}

	public var mask(default, set):BitmapData;

	function set_mask(value:BitmapData):BitmapData
	{
		this.uMask.input = value;
		return mask = value;
	}

	public var rainColor(default, set):FlxColor;
	
	function set_rainColor(color:FlxColor):FlxColor
	{
		this.uRainColor.value = [color.red / 255, color.green / 255, color.blue / 255];
		return rainColor = color;
	}

	public var lightMap(default, set):BitmapData;

	function set_lightMap(value:BitmapData):BitmapData
	{
		this.uLightMap.input = value;
		return lightMap = value;
	}

	public var numLightsSwag(default, set):Int = 0; // swag heads, we have never been more back (needs different name purely for hashlink casting fix)

	function set_numLightsSwag(value:Int):Int
	{
		this.numLights.value[0] = value;
		return numLightsSwag = value;
	}

	public function new()
	{
		super();
		this.uTime.value = [1.0];
		this.uScale.value = [1.0];
		this.uSpriteMode.value = [false];
		this.uIntensity.value = [0.5];
		this.uPuddleY.value = [0.0];
		this.uPuddleScaleY.value = [0.0];
		this.numLights.value = [0];
		uCameraBounds.value = [0, 0, FlxG.width, FlxG.height];
	    uFrameBounds.value = [0, 0, FlxG.width, FlxG.height];
		this.uScreenResolution.value = [FlxG.width, FlxG.height];

		this.rainColor = 0xFF6680cc;
	}

	public function update(elapsed:Float):Void
	{
		time += elapsed;
	}

	/*override function __processGLData(source:String, storageType:String):Void
	{
		super.__processGLData(source, storageType);
		if (storageType == 'uniform')
		{
			lights = [
				for (i in 0...MAX_LIGHTS)
				{
					position: addFloatUniform('lights[$i].position', 2),
					color: addFloatUniform('lights[$i].color', 3),
					radius: addFloatUniform('lights[$i].radius', 1),
				}
			];
		}
	}*/

	// Avoid allocating and uploading identical uniform arrays every frame.
	var lastScreenWidth:Float = -1;
	var lastScreenHeight:Float = -1;
	var lastViewLeft:Float = Math.NaN;
	var lastViewTop:Float = Math.NaN;
	var lastViewRight:Float = Math.NaN;
	var lastViewBottom:Float = Math.NaN;

	public function updateViewInfo(screenWidth:Float, screenHeight:Float, camera:FlxCamera):Void
	{
		if (screenWidth != lastScreenWidth || screenHeight != lastScreenHeight)
		{
			uScreenResolution.value = [screenWidth, screenHeight];
			lastScreenWidth = screenWidth;
			lastScreenHeight = screenHeight;
		}

		final left = camera.viewLeft;
		final top = camera.viewTop;
		final right = camera.viewRight;
		final bottom = camera.viewBottom;

		if (left != lastViewLeft || top != lastViewTop || right != lastViewRight || bottom != lastViewBottom)
		{
			uCameraBounds.value = [left, top, right, bottom];
			lastViewLeft = left;
			lastViewTop = top;
			lastViewRight = right;
			lastViewBottom = bottom;
		}
	}

	public function updateFrameInfo(frame:FlxFrame)
	{
		// NOTE: uv.width is actually the right pos and uv.height is the bottom pos
		uFrameBounds.value = [frame.uv.left, frame.uv.top, frame.uv.right, frame.uv.bottom];
	}
  
	/*override function __createGLProgram(vertexSource:String, fragmentSource:String):GLProgram
	{
	  try
	  {
		final res = super.__createGLProgram(vertexSource, fragmentSource);
		return res;
	  }
	  catch (error)
	  {
		Log.warn(error); // prevent the app from dying immediately
		return null;
	  }
	}*/

	@:access(openfl.display.ShaderParameter)
	function addFloatUniform(name:String, length:Int):ShaderParameter<Float>
	{
		final res = new ShaderParameter<Float>();
		res.name = name;
		res.type = [null, FLOAT, FLOAT2, FLOAT3, FLOAT4][length];
		res.__arrayLength = 1;
		res.__isFloat = true;
		res.__isUniform = true;
		res.__length = length;
		__paramFloat.push(res);
		return res;
	}
}