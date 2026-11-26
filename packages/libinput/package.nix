# libinput's Lua plugins with the Lua that wireplumber uses, rather than a Lua of their own.
# libinput asks for Lua 5.4 or later, and nixpkgs gives it 5.4 while wireplumber takes 5.5.
{ lua5_5, prev }:

prev.libinput.override { lua5_4 = lua5_5; }
