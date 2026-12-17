{
  stdenv,
  python3,
  fetchFromGitHub,
}:
let
  python = python3.withPackages (
    p: with p; [
      aiohttp
      tomlkit
    ]
  );
in
stdenv.mkDerivation rec {
  name = "flatpak-cargo-generator";
  src = fetchFromGitHub {
    owner = "flatpak";
    repo = "flatpak-builder-tools";
    rev = "9d86d336a39b9af38b86f114b6ce5820fe260f91";
    hash = "sha256-gKxnXQGICrWMkf3ZtiW694tMTichvdYx9x53P/wkZvE=";
  };
  dontUnpack = true;
  dontBuild = true;
  nativeBuildInputs = [ python ];
  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin
    cp $src/cargo/flatpak-cargo-generator.py $out/bin/${name}
    patchShebangs --build $out/bin/${name}
    chmod a+x $out/bin/${name}

    runHook postInstall
  '';
}
