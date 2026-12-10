class_name Modifiers
extends RefCounted
## The single aggregate of everything the player's upgrades change (DESIGN §9). Systems read it;
## gameplay never checks upgrade ids. S2 only needs the type for the WaveDirector signature: the
## upgrade framework (S3.1) fills it in. A default instance means "no upgrades".
