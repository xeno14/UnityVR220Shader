Shader "Unlit/VR220Shader"
{
	Properties
	{
		_MainTex ("Texture", 2D) = "white" {}
		_FOV ("Field of View (deg)", Range(1, 360)) = 220
		_Radius ("Image Circle Radius (1 = half image height)", Float) = 1.0
		_Center ("Image Circle Center Offset (uv)", Vector) = (0, 0, 0, 0)
		_Aspect ("Source Image Aspect (width / height)", Float) = 1.3333333
	}
	SubShader
	{
		Tags { "RenderType"="Opaque" }
		Cull Front	// 法線の反転
		LOD 100

		Pass
		{
			CGPROGRAM
			#pragma vertex vert
			#pragma fragment frag

			#include "UnityCG.cginc"

			struct appdata
			{
				float4 vertex : POSITION;
				float2 uv : TEXCOORD0;
			};

			struct v2f
			{
				float2 uv : TEXCOORD0;
				float4 vertex : SV_POSITION;
			};

			sampler2D _MainTex;
			float4 _MainTex_ST;
			float _FOV;
			float _Radius;
			float4 _Center;
			float _Aspect;	// 元画像のアスペクト比 (テクスチャは 2 のべき乗に丸められることがあるので TexelSize は使わない)

			v2f vert (appdata v)
			{
				v2f o;
				o.vertex = UnityObjectToClipPos(v.vertex);
				o.uv = TRANSFORM_TEX(v.uv, _MainTex);
				return o;
			}

			fixed4 frag (v2f i) : SV_Target
			{
				// 【仮定】
				// - 射影方式は等距離射影 (r ∝ 光軸からの角度)
				// - 魚眼画像の円は画像中心 + _Center にあり、半径は _Radius (画像縦幅の半分を 1 とする)
				// - 円周がちょうど画角 _FOV (VR220 なら 220度) に相当する

				const float PI = 3.14159265;
				const fixed4 BLACK = fixed4(0, 0, 0, 1);

				// 正距円筒図法の座標系
				// 経度 phi: uv.x = 0.75 が光軸 (正面)。法線を反転しているので左右反転込み
				// 緯度 theta: 0 = 真下, PI = 真上
				float phi = 2 * PI * (0.75 - i.uv.x);
				float theta = i.uv.y * PI;

				// 視線方向の単位ベクトル (z: 光軸, x: 右, y: 上)
				float3 d = float3(sin(theta) * sin(phi), -cos(theta), sin(theta) * cos(phi));

				// 光軸からの角度
				float alpha = acos(clamp(d.z, -1, 1));
				float halfFov = radians(_FOV) * 0.5;

				// 画角外は黒塗り
				if (alpha > halfFov)
					return BLACK;

				// 等距離射影: 像高は角度に比例し、alpha = halfFov で円周 (半径 _Radius) に一致
				float r = _Radius * alpha / halfFov;
				float len = length(d.xy);
				float2 p = len > 1e-6 ? d.xy / len * r : float2(0, 0);

				// 画像のuv座標への変換 (画像縦幅 = 2, 横幅 = 2 * アスペクト比)
				float2 uv_img = float2(p.x / (2 * _Aspect), p.y / 2) + 0.5 + _Center.xy;

				// 画像外 (センサーでケラれた上下端など) は黒塗り
				if (any(uv_img < 0) || any(uv_img > 1))
					return BLACK;

				return tex2D(_MainTex, uv_img);
			}
			ENDCG
		}
	}
}
