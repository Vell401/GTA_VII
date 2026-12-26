[CmdletBinding()]
param(
    [switch] $Check,
    [switch] $CheckInteractions,
    [string] $ValidateJobs,
    [switch] $Editor,
    [switch] $DevTool,
    [switch] $Island,
    [switch] $PlayIsland,
    [switch] $Release,
    [switch] $Compatibility,
    [switch] $Fullscreen,
    [switch] $Evening,
    [switch] $Villa,
    [switch] $Vehicles,
    [switch] $Aircraft,
    [switch] $Architecture,
    [switch] $ArchitectureTour,
    [switch] $Streetscape,
    [switch] $RoadKit,
    [string] $ValidatePlan,
    [ValidatePattern('^[1-9][0-9]*x[1-9][0-9]*$')]
    [string] $Resolution,
    [string] $GodotPath
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (@($Check, $CheckInteractions, $ValidateJobs, $Editor, $DevTool, $Villa, $Vehicles, $Aircraft, $Architecture, $ArchitectureTour, $Streetscape, $RoadKit, $ValidatePlan).Where({ $_ }).Count -gt 1) {
    throw 'Choose one of -DevTool, -Check, -CheckInteractions, -ValidateJobs, -ValidatePlan, -Editor, -Villa, -Vehicles, -Aircraft, -Architecture, -ArchitectureTour, -Streetscape or -RoadKit.'
}

if ($Island -and $PlayIsland) {
    throw 'Choose either -Island or -PlayIsland.'
}
if (($Island -or $PlayIsland -or $Release) -and @($Check, $CheckInteractions, $ValidateJobs, $Editor, $Villa, $Vehicles, $Aircraft, $Architecture, $ArchitectureTour, $Streetscape, $RoadKit, $ValidatePlan).Where({ $_ }).Count) {
    throw 'Use -Island, -PlayIsland and -Release with the city editor.'
}

if (-not $GodotPath) {
    $GodotPath = $env:GODOT_PATH
}
if (-not $GodotPath) {
    $localDirectories = @($env:LOCALAPPDATA, (Join-Path $env:USERPROFILE 'AppData/Local')) | Select-Object -Unique
    foreach ($localDirectory in $localDirectories) {
        $packages = Join-Path $localDirectory 'Microsoft/WinGet/Packages'
        if (-not (Test-Path -LiteralPath $packages)) {
            continue
        }
        $GodotPath = Get-ChildItem -LiteralPath $packages -Directory -Filter 'GodotEngine.GodotEngine_*' |
            ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter 'Godot_v4*-stable_win64_console.exe' } |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1 -ExpandProperty FullName
        if ($GodotPath) {
            break
        }
    }
}
if (-not $GodotPath) {
    $GodotPath = Get-Command godot.exe, godot4.exe, godot.cmd -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty Source
}
if (-not $GodotPath) {
    throw 'Godot 4 executable was not found. Supply its path with -GodotPath.'
}

$logDir = Join-Path $project '.godot'
[void](New-Item -ItemType Directory -Force -Path $logDir)
$logPath = Join-Path $logDir 'library-run.log'

if (-not $Editor) {
    $assetRoots = @(
        (Join-Path $project 'assets'),
        (Join-Path $project 'locations/casa_de_la_garza/art'),
        (Join-Path $project 'locations/las_terrazas/art'),
        (Join-Path $project 'locations/ocean_line/ocean_line_train.glb')
    )
    $needsImport = Get-ChildItem -LiteralPath $assetRoots -File -Recurse |
        Where-Object {
            $source = $_
            if ($source.Extension -notin '.jpg', '.png', '.hdr', '.ogg', '.wav', '.mp3', '.glb') {
                return $false
            }
            $importSettings = $source.FullName + '.import'
            if (-not (Test-Path -LiteralPath $importSettings -PathType Leaf)) {
                return $true
            }
            $settings = Get-Content -LiteralPath $importSettings -Raw
            $outputs = [regex]::Matches($settings, '(?m)^path(?:\.[\w.]+)?="res://([^"]+)"\r?$')
            if ($outputs.Count -eq 0) {
                return $true
            }
            foreach ($output in $outputs) {
                $cachedPath = Join-Path $project $output.Groups[1].Value
                $cached = Get-Item -LiteralPath $cachedPath -ErrorAction SilentlyContinue
                if (-not $cached) {
                    return $true
                }
                if ($cached.LastWriteTimeUtc -lt $source.LastWriteTimeUtc) {
                    # Godot keeps the previous cache file when a generator rewrites identical bytes.
                    $digestPath = $cached.FullName -replace '(-[0-9a-f]{32})\..+$', '$1.md5'
                    if ($digestPath -eq $cached.FullName -or -not (Test-Path -LiteralPath $digestPath -PathType Leaf)) {
                        return $true
                    }
                    $digest = [regex]::Match((Get-Content -LiteralPath $digestPath -Raw), 'source_md5="([0-9a-fA-F]{32})"')
                    if (-not $digest.Success -or $digest.Groups[1].Value -ne (Get-FileHash -LiteralPath $source.FullName -Algorithm MD5).Hash) {
                        return $true
                    }
                }
            }
            return $false
        } |
        Select-Object -First 1
    if ($Release -and (-not (Test-Path -LiteralPath (Join-Path $logDir 'uid_cache.bin')) -or
            -not (Test-Path -LiteralPath (Join-Path $logDir 'global_script_class_cache.cfg')))) {
        $needsImport = $true
    }
    if ($needsImport) {
        $importLog = Join-Path $logDir 'library-import.log'
        & $GodotPath --headless --path $project --log-file $importLog --editor --import
        if ($LASTEXITCODE -ne 0) {
            throw "Godot could not import the library assets. See $importLog."
        }
    }
}

$engineArgs = @('--path', $project)
# The Windows export template opens project.godot next to its executable.
# It cannot take --path or a scene override. Use the same files as F5.
if ($Release) {
    $version = & $GodotPath --version | Select-Object -First 1
    if ($version -notmatch '^(4\.\d+(?:\.\d+)?\.\w+)\.') {
        throw "Cannot identify the Godot version from $version"
    }
    $folder = $Matches[1]
    $roots = @((Join-Path $env:APPDATA 'Godot'))
    $installDir = Split-Path -Parent $GodotPath
    if ($installDir) { $roots += Join-Path $installDir 'editor_data' }
    $template = $roots | ForEach-Object {
        Join-Path $_ "export_templates/$folder/windows_release_x86_64.exe"
    } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if (-not $template) {
        Write-Warning "Godot $folder Windows release template missing. Using the editor executable."
        $Release = $false
    } else {
        $digest = (Get-FileHash -LiteralPath $template -Algorithm SHA256).Hash
        $player = Join-Path $project ("LumaBay.local." + $digest.Substring(0, 12) + '.exe')
        if (-not (Test-Path -LiteralPath $player)) {
            [System.IO.File]::Copy($template, $player)
        }
        if ((Get-FileHash -LiteralPath $player -Algorithm SHA256).Hash -ne $digest) {
            throw "Local player differs from the installed template. Check $player."
        }
        $GodotPath = $player
        $engineArgs = @()
        Write-Output "LUMA_RUNTIME $folder release"
    }
}
if ($Compatibility) { $engineArgs += @('--rendering-method', 'gl_compatibility') }
if ($ValidatePlan) {
    $planPath = (Resolve-Path -LiteralPath $ValidatePlan).Path
    & $GodotPath @engineArgs --headless --log-file (Join-Path $logDir "validate-plan-$PID.log") --script res://tools/city_editor/validate_plan.gd -- $planPath
    exit $LASTEXITCODE
}
if ($ValidateJobs) {
    $jobs = (Resolve-Path -LiteralPath $ValidateJobs).Path
    & $GodotPath @engineArgs --headless --log-file (Join-Path $logDir "validate-jobs-$PID.log") --script res://tools/game/session/check_jobs.gd -- $jobs
    exit $LASTEXITCODE
}
if ($Check -or $CheckInteractions) {
    $checks = [ordered]@{
        # Check the shipped plan against the same terrain, road kit and routes as the editor.
        'tools/city_editor/validate_plan.gd' = 'CITY_PLAN_OK'
        'tools/city_editor/check_document.gd' = 'CITY_EDITOR_DOCUMENT_CHECK'
        'tools/city_editor/check_editor.gd' = 'CITY_EDITOR_UI_CHECK'
        'tools/city_editor/check_navigation.gd' = 'CITY_EDITOR_NAVIGATION_CHECK'
        'tools/city_editor/check_roads.gd' = 'CITY_EDITOR_ROAD_CHECK'
        'tools/city_editor/check_ground.gd' = 'CITY_EDITOR_GROUND_CHECK'
        'tools/city_editor/check_shore_water.gd' = 'SHORE_WATER_CHECK'
        'locations/luma_bay/checks/check_quay_paint.gd' = 'QUAY_PAINT_CHECK'
        'locations/luma_bay/checks/check_airfield.gd' = 'JUNIPER_AIRFIELD_CHECK'
        'tools/city_editor/check_paving.gd' = 'CITY_EDITOR_PAVING_CHECK'
        'tools/city_editor/check_terrain.gd' = 'CITY_TERRAIN_CHECK'
        'tools/city_editor/check_terrain_edges.gd' = 'TERRAIN_EDGES_CHECK'
        'tools/city_editor/check_plantings.gd' = 'CITY_PLANTINGS_CHECK'
        'tools/streetscape/check_plant_lod.gd' = 'PLANT_LOD_CHECK'
        'tools/streetscape/check_horizon_canopy.gd' = 'HORIZON_CANOPY_CHECK'
        'tools/city_editor/check_route_network.gd' = 'ROUTE_NETWORK'
        'tools/city_editor/check_route_network_editor.gd' = 'ROUTE_EDITOR'
        'tools/city_editor/check_route_picker.gd' = 'ROUTE_PICKER_CHECK'
        'tools/city_editor/check_signals.gd' = 'CITY_TRAFFIC_SIGNALS_CHECK'
        'tools/city_editor/check_city_motion.gd' = 'CITY_MOTION'
        'tools/city_editor/check_natural_motion.gd' = 'NATURAL_MOTION'
        'tools/city_editor/check_planning.gd' = 'CITY_PLANNING_CHECK'
        'tools/game/cars/check_cars.gd' = 'CAR_DRIVING_CHECK'
        'tools/game/cars/check_tyre_grip.gd' = 'TYRE_GRIP_CHECK'
        'tools/game/cars/check_sport_steering.gd' = 'SPORT_STEERING_CHECK'
        'tools/game/cars/check_impact_recovery.gd' = 'IMPACT_RECOVERY_CHECK'
        'tools/game/cars/check_chassis.gd' = 'CHASSIS_CHECK'
        'tools/game/cars/check_contacts.gd' = 'CAR_CONTACT_CHECK'
        'tools/game/player/check_pedestrian_contacts.gd' = 'PEDESTRIAN_CONTACT_CHECK'
        'tools/game/player/check_native_contacts.gd' = 'NATIVE_CONTACT_CHECK'
        'tools/game/check_traffic_contacts.gd' = 'TRAFFIC_CONTACTS'
        'tools/game/check_traffic_recovery.gd' = 'TRAFFIC_RECOVERY'
        'tools/game/player/check_player.gd' = 'GAME_PLAYER_CHECK'
        'tools/game/player/check_wardrobe.gd' = 'WARDROBE_CHECK'
        'tools/game/player/check_drive_presentation.gd' = 'DRIVE_PRESENTATION_CHECK'
        'tools/game/session/check_drive_hud.gd' = 'DRIVE_HUD_CHECK'
        'tools/game/player/check_pilot.gd' = 'PILOT_INPUT_CHECK'
        'tools/game/player/check_chase.gd' = 'CAR_CAMERA_CHECK'
        'tools/game/transit/check_drive.gd' = 'TRANSIT_DRIVE_CHECK'
        'tools/game/transit/check_flight.gd' = 'FLIGHT_DYNAMICS_CHECK'
        'tools/game/transit/check_ports.gd' = 'TRANSIT_PORTS_CHECK'
        'tools/game/transit/check_audio.gd' = 'TRANSIT_AUDIO_CHECK'
        'tools/game/check_soundscape.gd' = 'SOUNDSCAPE_CHECK'
        'tools/game/session/check_audio_warmup.gd' = 'AUDIO_WARMUP_CHECK'
        'tools/game/session/check_session.gd' = 'GAME_SESSION_CHECK'
        'tools/game/session/check_building_lod.gd' = 'BUILDING_LOD_CHECK'
        'tools/city_editor/check_facade_finishes.gd' = 'FACADE_FINISHES_CHECK'
        'tools/game/session/check_parked_lod.gd' = 'PARKED_LOD_CHECK'
        'tools/game/check_parking_poses.gd' = 'PARKING_POSES_CHECK'
        'tools/game/session/check_road_lod.gd' = 'ROAD_LOD'
        'tools/game/session/check_road_editor_lod.gd' = 'ROAD_EDITOR_LOD'
        'tools/city_editor/check_preview_geometry.gd' = 'PREVIEW_GEOMETRY_CHECK'
        'tools/city_editor/check_preview_resume.gd' = 'PREVIEW_RESUME_CHECK'
        'tools/game/session/check_district_geometry.gd' = 'DISTRICT_GEOMETRY_CHECK'
        'tools/game/session/check_block_details.gd' = 'BLOCK_DETAILS_CHECK'
        'tools/city_editor/check_time_of_day.gd' = 'TIME_OF_DAY_CHECK'
        'tools/game/session/check_minimap.gd' = 'MINIMAP_CHECK'
        'tools/game/session/check_map_navigation.gd' = 'MAP_NAVIGATION_CHECK'
        'tools/game/session/check_campaign.gd' = 'CAMPAIGN_CHECK'
        'tools/game/session/check_job_book.gd' = 'JOB_BOOK_CHECK'
        'tools/game/session/check_jobs.gd' = 'JOBS_CHECK'
        'tools/game/session/check_patrol.gd' = 'PATROL_CHECK'
        'tools/game/session/check_contacts.gd' = 'CONTACTS_CHECK'
        'tools/game/session/check_outing.gd' = 'OUTING_CHECK'
        'tools/game/interactions/check_interactions.gd' = 'GAME_INTERACTIONS_CHECK'
        'tools/game/interactions/neighbours/check_street_objects.gd' = 'STREET_OBJECTS_CHECK'
        'tools/game/interactions/neighbours/check_neighbours.gd' = 'NEIGHBOURS_CHECK'
        'tools/game/interactions/neighbours/check_furniture.gd' = 'FURNITURE_CHECK'
        'tools/game/interactions/neighbours/check_gifts.gd' = 'NEIGHBOUR_GIFTS_CHECK'
        'tools/game/interactions/neighbours/check_advice.gd' = 'NEIGHBOUR_ADVICE_CHECK'
        'tools/game/interactions/neighbours/check_reunion.gd' = 'NEIGHBOUR_REUNION_CHECK'
        'tools/game/interactions/neighbours/check_shop_talk.gd' = 'SHOP_TALK_CHECK'
        'tools/game/interactions/shop_hosts/check_hosts.gd' = 'SHOP_HOSTS_CHECK'
        'tools/game/interactions/shop_hosts/check_plan_shops.gd' = 'PLAN_SHOPS_CHECK'
        'tools/game/interactions/commerce/check_bank.gd' = 'BANK_CHECK'
        'tools/game/interactions/commerce/check_frontages.gd' = 'SHOP_FRONTAGE_CHECK'
        'tools/game/interactions/commerce/check_goods.gd' = 'GOODS_CHECK'
        'tools/game/interactions/commerce/check_favourite.gd' = 'FAVOURITE_CHECK'
        'tools/game/interactions/commerce/check_shopping.gd' = 'SHOPPING_CHECK'
        'tools/game/interactions/commerce/check_shifts.gd' = 'SHIFT_LEDGER_CHECK'
        'tools/game/interactions/commerce/check_work_places.gd' = 'WORK_PLACES_CHECK'
        'tools/game/interactions/commerce/check_orders.gd' = 'ORDER_PLAY_CHECK'
        'tools/game/interactions/commerce/check_cargo_book.gd' = 'CARGO_LEDGER_CHECK'
        'tools/game/interactions/commerce/check_cargo_routes.gd' = 'CARGO_ROUTES_CHECK'
        'tools/game/interactions/commerce/check_cargo_drive.gd' = 'CARGO_DRIVE_CHECK'
        'tools/game/interactions/commerce/check_cargo_restore.gd' = 'CARGO_RESTORE_CHECK'
        'tools/game/interactions/commerce/check_cargo_fleet.gd' = 'CARGO_FLEET_CHECK'
        'tools/game/interactions/commerce/check_mesa_kerb.gd' = 'MESA_KERB_CHECK'
        'tools/game/interactions/taxi/check_fares.gd' = 'TAXI_FARES_CHECK'
        'tools/game/interactions/taxi/check_service.gd' = 'TAXI_SERVICE_CHECK'
        'tools/game/interactions/taxi/check_passenger.gd' = 'TAXI_PASSENGER_CHECK'
        'tools/game/interactions/taxi/check_driver.gd' = 'TAXI_DRIVER_CHECK'
        'tools/game/interactions/taxi/check_cabins.gd' = 'DRIVER_CABINS_CHECK'
        'tools/game/interactions/taxi/check_suntrail.gd' = 'SUNTRAIL_DRIVER_CHECK'
        'tools/game/interactions/taxi/check_hands.gd' = 'DRIVER_HANDS_CHECK'
        'tools/game/interactions/gestures/check_gestures.gd' = 'GESTURES_CHECK'
        'tools/game/interactions/gestures/check_carry.gd' = 'CARRY_CHECK'
        'tools/game/interactions/gestures/check_grip.gd' = 'FLOWER_GRIP_CHECK'
        'tools/game/interactions/gestures/bake_cups.gd' = 'DRINK_PROPS_CHECK'
        'tools/game/interactions/gestures/check_sip.gd' = 'SIP_CHECK'
        'tools/game/interactions/gestures/check_sip_pose.gd' = 'SIP_POSE_CHECK'
        'tools/game/interactions/vehicles/check_actions.gd' = 'VEHICLE_ACTIONS_CHECK'
        'tools/game/interactions/vehicles/check_access.gd' = 'VEHICLE_ACCESS_CHECK'
        'tools/game/interactions/vehicles/check_lamps.gd' = 'VEHICLE_LAMPS_CHECK'
        'tools/game/interactions/mesa/check_home_hint.gd' = 'MESA_HOME_HINT_CHECK'
        'tools/game/interactions/mesa/check_mesa.gd' = 'MESA_INTERACTIONS_CHECK'
        'tools/game/interactions/mesa/check_magnets.gd' = 'MAGNETS_CHECK'
        'tools/game/interactions/map/check_priority.gd' = 'MAP_PRIORITY_CHECK'
        'tools/game/interactions/map/check_static_targets.gd' = 'STATIC_TARGETS_CHECK'
        'tools/game/interactions/map/check_places.gd' = 'MAP_PLACES_CHECK'
        'tools/game/interactions/map/check_map_return.gd' = 'MAP_RETURN_CHECK'
        'tools/game/interactions/rides/check_stops.gd' = 'BUS_STOPS_CHECK'
        'tools/game/interactions/rides/check_rides.gd' = 'BUS_RIDE_CHECK'
        'tools/game/interactions/rides/check_plans.gd' = 'BUS_PLAN_CHECK'
        'tools/game/interactions/journey/check_journey.gd' = 'CITY_JOURNEY_CHECK'
        'tools/game/interactions/journey/check_editor_journey.gd' = 'EDITOR_JOURNEY_CHECK'
        'tools/game/session/check_time_map.gd' = 'TIME_MAP_CHECK'
        'tools/game/session/check_flight_ui.gd' = 'FLIGHT_UI_CHECK'
        'tools/game/launcher/check_launcher.gd' = 'GAME_LAUNCHER_CHECK'
        'tools/roads/check_workshop.gd' = 'ROAD_WORKSHOP_CHECK'
        'tools/roads/check_curves.gd' = 'ROAD_CURVE_CHECK'
        'tools/roads/check_interchange.gd' = 'ROAD_INTERCHANGE_CHECK'
        'tools/roads/check_kit_lighting.gd' = 'ROAD_KIT_LIGHTS'
        'tools/roads/check_lighting_survey.gd' = 'LIGHTING_SURVEY'
        'tools/roads/check_fixture_cache.gd' = 'FIXTURE_CACHE_CHECK'
        'tools/roads/check_fixture_shadows.gd' = 'FIXTURE_SHADOWS'
        'tools/roads/check_terrain_portals.gd' = 'ROAD_CITY_PORTAL_CHECK'
        'tools/roads/check_city_network.gd' = 'NORTHSPAN_CITY_CHECK'
        'tools/check_asset_inspection.gd' = 'ASSET_INSPECTION_CHECK'
        'tools/architecture/review.gd' = 'ARCHITECTURE_REVIEW'
        'tools/architecture/check_district.gd' = 'ARCHITECTURE_DISTRICT_CHECK'
        'tools/streetscape/review.gd' = 'STREETSCAPE_REVIEW'
        'tools/streetscape/check_access.gd' = 'FIXTURE_ACCESS_CHECK'
        'scripts/life/check_pedestrian_models.gd' = 'PEDESTRIAN_MODEL_CHECK'
        'tools/check_vehicle_fleet.gd' = 'VEHICLE_FLEET_CHECK'
        'tools/vessels/check_vessels.gd' = 'VESSEL_LIBRARY_CHECK'
        'tools/aircraft/check_aircraft.gd' = 'AIRCRAFT_LIBRARY_CHECK'
        'locations/ocean_line/check_train.gd' = 'OCEAN_LINE_CHECK'
        'locations/las_terrazas/check_walk.gd' = 'PENTHOUSE_CHECK'
        'locations/casa_de_la_garza/checks/check_house.gd' = 'ESTATE_CHECK'
        'locations/casa_de_la_garza/checks/check_wardrobe.gd' = 'WARDROBE'
        'locations/casa_de_la_garza/checks/check_basement.gd' = 'ESTATE_BASEMENT_CHECK'
        'locations/casa_de_la_garza/checks/check_island_lot.gd' = 'GARZA_ISLAND_LOT'
        'locations/casa_de_la_garza/checks/check_island_interactions.gd' = 'GARZA_ISLAND_INTERACTIONS'
    }
    $batch = @($checks.GetEnumerator())
    if ($CheckInteractions) {
        $batch = $batch.Where({ $_.Key -like 'tools/game/interactions/*' })
    }
    foreach ($entry in $batch) {
        $testLog = Join-Path $logDir ($entry.Value.ToLowerInvariant() + '.log')
        # Exercise rendered poses between 60 Hz physics ticks in the driver test.
        $frameRate = if ($entry.Value -eq 'DRIVE_PRESENTATION_CHECK') { 165 } else { 60 }
        $testArgs = @()
        if ($entry.Value -eq 'CITY_PLAN_OK') {
            $testArgs = @('--', 'res://locations/luma_bay/island.json')
        }
        & $GodotPath @engineArgs --headless --fixed-fps $frameRate --log-file $testLog --script ('res://' + $entry.Key) @testArgs
        $testResult = $LASTEXITCODE
        $log = Get-Content -LiteralPath $testLog -Raw
        if ($testResult -ne 0 -or $log -notmatch ('(?m)^' + $entry.Value) -or $log -match '(?m)^(SCRIPT ERROR|SHADER ERROR|ERROR):') {
            throw "Check failed for $($entry.Key). See $testLog."
        }
    }
    $summary = if ($CheckInteractions) { 'INTERACTIONS_CHECK' } else { 'LIBRARY_CHECK' }
    Write-Output "$summary $($batch.Count) passed"
    exit 0
}

$engineArgs += @('--log-file', $logPath)
$viewArgs = @()
if ($Editor) {
    $engineArgs += '--editor'
} elseif ($Architecture -or $Vehicles -or $Aircraft -or $Streetscape) {
    $engineArgs += 'res://scenes/asset_browser.tscn'
    if ($Vehicles) { $viewArgs += '--vehicles' }
    if ($Aircraft) { $viewArgs += '--aircraft' }
    if ($Architecture) { $viewArgs += '--architecture' }
    if ($Streetscape) { $viewArgs += '--streetscape' }
} elseif ($ArchitectureTour) {
    $engineArgs += 'res://scenes/architecture_district.tscn'
    if ($Resolution -and -not $Fullscreen) { $viewArgs += "--tour-resolution=$Resolution" }
} elseif ($Villa) {
    $engineArgs += 'res://locations/casa_de_la_garza/visit.tscn'
} elseif ($RoadKit) {
    $engineArgs += 'res://scenes/road_workshop.tscn'
    if ($Resolution -and -not $Fullscreen) { $viewArgs += "--workshop-resolution=$Resolution" }
} else {
    if (-not $Release) { $engineArgs += 'res://scenes/city_editor.tscn' }
    if ($Island) { $viewArgs += '--devtool-island' }
    if ($PlayIsland) { $viewArgs += '--devtool-play-island' }
    if ($Resolution -and -not $Fullscreen) { $viewArgs += "--devtool-resolution=$Resolution" }
}
if ($Fullscreen) {
    # Godot fits the fullscreen window to the current display, including non-QHD monitors.
    if ($Resolution) { $engineArgs += @('--resolution', $Resolution) }
    $engineArgs += '--fullscreen'
} elseif ($Resolution) {
    $engineArgs += @('--windowed', '--resolution', $Resolution)
}
if ($Evening) { $viewArgs += '--evening' }
if ($viewArgs.Count -gt 0) { $engineArgs += @('--') + $viewArgs }
if ($Fullscreen) {
    # Keep console output for import and checks. Let the double-click launcher exit after startup.
    $guiPath = $GodotPath -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $guiPath -PathType Leaf)) { $guiPath = $GodotPath }
    $quotedArgs = $engineArgs | ForEach-Object { '"' + $_ + '"' }
    Start-Process -FilePath $guiPath -WorkingDirectory $project -ArgumentList $quotedArgs
    exit 0
}
& $GodotPath @engineArgs
exit $LASTEXITCODE
