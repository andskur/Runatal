#!/usr/bin/env python3
"""Generate Runatal.xcodeproj deterministically without external tools."""

from __future__ import annotations

import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "Runatal.xcodeproj" / "project.pbxproj"

SHARED_CORE = [
    "BindruneHelper.swift",
    "InscriptionPhotoStore.swift",
    "InscriptionsCatalog.swift",
    "ScreenLoadGate.swift",
    "LegacyDatabaseCleaner.swift",
    "PhotoViewerGestureDecider.swift",
    "RuneGlossFormatter.swift",
    "RuneInscriptionIndex.swift",
    "RuneKenningsPresenter.swift",
    "RuneRelationsResolver.swift",
    "RunatalEngine.swift",
    "RunatalErrorFormatter.swift",
    "RunatalReadService.swift",
    "RunatalStore.swift",
    "StavelessFont.swift",
]
SHARED_VIEWS = [
    "BindruneViews.swift",
    "InscriptionPhotoViews.swift",
    "InscriptionsView.swift",
    "RunatalFontHelpers.swift",
    "RunatalNavigation.swift",
    "RunatalRootView.swift",
    "RunesView.swift",
    "RuneDetailView.swift",
    "PoemsView.swift",
    "WriteView.swift",
    "MoreView.swift",
]
SHARED_RESOURCES = [
    "PrivacyInfo.xcprivacy",
    "Localizable.xcstrings",
    "BabelStoneRunicStaveless.ttf",
]
MAP_CORE = [
    "InscriptionsMapSupport.swift",
]
MAP_VIEWS = [
    "InscriptionsMapViews.swift",
]
KEYBOARD_SOURCES = [
    ("Keyboard/KeyboardViewController.swift", "KeyboardViewController.swift"),
    ("Keyboard/RuneBindruneController.swift", "RuneBindruneController.swift"),
    ("Keyboard/RuneKeyboardLayout.swift", "RuneKeyboardLayout.swift"),
    ("Keyboard/RuneKeyboardTouchEngine.swift", "RuneKeyboardTouchEngine.swift"),
    ("Keyboard/RuneKeyboardSurfaceView.swift", "RuneKeyboardSurfaceView.swift"),
    ("Keyboard/Generated/RuneBindruneTables.swift", "RuneBindruneTables.swift"),
    ("Keyboard/Generated/RuneKeyboardTables.swift", "RuneKeyboardTables.swift"),
]

def uid(prefix: str, n: int) -> str:
    return f"{prefix}{n:020X}"[:24]

def build_pbxproj() -> str:
    # Deterministic 24-hex IDs grouped by prefix.
    bf_lines: list[str] = []
    fr_lines: list[str] = []
    groups: dict[str, list[str]] = {}

    # Shared files refs
    core_refs = {}
    for i, name in enumerate(SHARED_CORE, 1):
        rid = uid("2001", i)
        core_refs[name] = rid
        fr_lines.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{name}"; sourceTree = "<group>"; }};')
    for i, name in enumerate(MAP_CORE, 1):
        rid = uid("2021", i)
        core_refs[name] = rid
        fr_lines.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{name}"; sourceTree = "<group>"; }};')
    view_refs = {}
    for i, name in enumerate(SHARED_VIEWS, 1):
        rid = uid("2002", i)
        view_refs[name] = rid
        fr_lines.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{name}"; sourceTree = "<group>"; }};')
    for i, name in enumerate(MAP_VIEWS, 1):
        rid = uid("2022", i)
        view_refs[name] = rid
        fr_lines.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{name}"; sourceTree = "<group>"; }};')
    res_refs = {}
    for i, name in enumerate(SHARED_RESOURCES, 1):
        rid = uid("2003", i)
        res_refs[name] = rid
        if name.endswith(".xcprivacy"):
            ftype = "text.xml"
        elif name.endswith(".ttf"):
            ftype = "file"
        else:
            ftype = "text.json.xcstrings"
        fr_lines.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; path = "{name}"; sourceTree = "<group>"; }};')

    # Platform files
    ios_app_ref = uid("2010", 1)
    ios_assets_ref = uid("2010", 2)
    mac_app_ref = uid("2011", 1)
    watch_app_ref = uid("2012", 1)
    watch_assets_ref = uid("2012", 2)
    kb_font_ref = uid("2013", 1)
    kb_wurda_font_ref = uid("2013", 3)
    kb_plist_ref = uid("2013", 2)
    test_file_ref = uid("2014", 1)
    test_photo_file_ref = uid("2014", 2)
    ui_test_file_ref = uid("2014", 3)
    packs_ref = uid("2015", 1)
    photos_ref = uid("2015", 2)
    map_ref = uid("2015", 3)
    mac_entitlements_ref = uid("2011", 2)

    fr_lines += [
        f'\t\t{ios_app_ref} /* RunatalApp.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "RunatalApp.swift"; sourceTree = "<group>"; }};',
        f'\t\t{ios_assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = "Source/Assets.xcassets"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{mac_app_ref} /* RunatalMacApp.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "RunatalMacApp.swift"; sourceTree = "<group>"; }};',
        f'\t\t{mac_entitlements_ref} /* RunatalMac.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = "RunatalMac.entitlements"; sourceTree = "<group>"; }};',
        f'\t\t{watch_app_ref} /* RunatalWatchApp.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "RunatalWatchApp.swift"; sourceTree = "<group>"; }};',
        f'\t\t{watch_assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = "WatchApp/Assets.xcassets"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{kb_font_ref} /* NotoSansRunic-Regular.ttf */ = {{isa = PBXFileReference; lastKnownFileType = file; path = "Keyboard/Resources/NotoSansRunic-Regular.ttf"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{kb_wurda_font_ref} /* WurdaRunes-Regular.ttf */ = {{isa = PBXFileReference; lastKnownFileType = file; path = "Keyboard/Resources/WurdaRunes-Regular.ttf"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{kb_plist_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = "futhark keyboard/Info.plist"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{test_file_ref} /* RunatalDataTests.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "RunatalDataTests.swift"; sourceTree = "<group>"; }};',
        f'\t\t{test_photo_file_ref} /* InscriptionPhotoTests.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "InscriptionPhotoTests.swift"; sourceTree = "<group>"; }};',
        f'\t\t{ui_test_file_ref} /* InscriptionsMapUITests.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "Tests/RunatalUITests/InscriptionsMapUITests.swift"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{packs_ref} /* Packs */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = "Resources/Packs"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{photos_ref} /* Photos */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = "Resources/Photos"; sourceTree = SOURCE_ROOT; }};',
        f'\t\t{map_ref} /* Map */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = "Resources/Map"; sourceTree = SOURCE_ROOT; }};',
    ]

    kb_refs = {}
    for i, (full, name) in enumerate(KEYBOARD_SOURCES, 1):
        rid = uid("2016", i)
        kb_refs[name] = rid
        fr_lines.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{full}"; sourceTree = SOURCE_ROOT; }};')

    # Product refs
    prod_ios = uid("3001", 1)
    prod_mac = uid("3001", 2)
    prod_watch = uid("3001", 3)
    prod_kb = uid("3001", 4)
    prod_tests = uid("3001", 5)
    prod_uitests = uid("3001", 6)

    fr_lines += [
        f'\t\t{prod_ios} /* Runatal.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Runatal.app; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{prod_mac} /* Runatal.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = "Runatal.app"; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{prod_watch} /* RunatalWatch.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = RunatalWatch.app; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{prod_kb} /* FutharkKeyboard.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = FutharkKeyboard.appex; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{prod_tests} /* RunatalTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = RunatalTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{prod_uitests} /* RunatalUITests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = RunatalUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};',
    ]

    # Build files helper
    def add_bf(prefix: str, target_files: list[tuple[str, str]]) -> list[str]:
        ids = []
        for i, (fid, comment) in enumerate(target_files, 1):
            bid = uid(prefix, i)
            ids.append(bid)
            bf_lines.append(f'\t\t{bid} /* {comment} */ = {{isa = PBXBuildFile; fileRef = {fid} /* {comment} */; }};')
        return ids

    ios_src_bfs = add_bf("1101", [(ios_app_ref, "RunatalApp.swift")] + [(core_refs[n], n) for n in SHARED_CORE + MAP_CORE] + [(view_refs[n], n) for n in SHARED_VIEWS + MAP_VIEWS] + [(kb_refs["RuneKeyboardTables.swift"], "RuneKeyboardTables.swift")])
    ios_res_bfs = add_bf("1102", [(ios_assets_ref, "Assets.xcassets"), (packs_ref, "Packs"), (photos_ref, "Photos"), (map_ref, "Map")] + [(res_refs[n], n) for n in SHARED_RESOURCES])

    mac_src_bfs = add_bf("1201", [(mac_app_ref, "RunatalMacApp.swift")] + [(core_refs[n], n) for n in SHARED_CORE + MAP_CORE] + [(view_refs[n], n) for n in SHARED_VIEWS + MAP_VIEWS] + [(kb_refs["RuneKeyboardTables.swift"], "RuneKeyboardTables.swift")])
    mac_res_bfs = add_bf("1202", [(ios_assets_ref, "Assets.xcassets"), (packs_ref, "Packs"), (photos_ref, "Photos"), (map_ref, "Map")] + [(res_refs[n], n) for n in SHARED_RESOURCES])

    watch_src_bfs = add_bf("1301", [(watch_app_ref, "RunatalWatchApp.swift"), (view_refs["RunatalFontHelpers.swift"], "RunatalFontHelpers.swift")] + [(core_refs[n], n) for n in SHARED_CORE] + [(kb_refs["RuneKeyboardTables.swift"], "RuneKeyboardTables.swift")])
    watch_res_bfs = add_bf("1302", [(watch_assets_ref, "Assets.xcassets"), (packs_ref, "Packs")] + [(res_refs[n], n) for n in SHARED_RESOURCES])

    kb_src_bfs = add_bf("1401", [(kb_refs[n], n) for _, n in KEYBOARD_SOURCES])
    kb_res_bfs = add_bf("1402", [(kb_wurda_font_ref, "WurdaRunes-Regular.ttf"), (kb_font_ref, "NotoSansRunic-Regular.ttf"), (res_refs["PrivacyInfo.xcprivacy"], "PrivacyInfo.xcprivacy")])

    test_src_bfs = add_bf("1501", [(test_file_ref, "RunatalDataTests.swift"), (test_photo_file_ref, "InscriptionPhotoTests.swift")] + [(core_refs[n], n) for n in SHARED_CORE + MAP_CORE] + [(kb_refs["RuneBindruneController.swift"], "RuneBindruneController.swift"), (kb_refs["RuneBindruneTables.swift"], "RuneBindruneTables.swift"), (kb_refs["RuneKeyboardLayout.swift"], "RuneKeyboardLayout.swift"), (kb_refs["RuneKeyboardTouchEngine.swift"], "RuneKeyboardTouchEngine.swift"), (kb_refs["RuneKeyboardTables.swift"], "RuneKeyboardTables.swift")])
    uitest_src_bfs = add_bf("1701", [(ui_test_file_ref, "InscriptionsMapUITests.swift")])

    # Embed Watch & Keyboard in iOS app
    embed_watch_bf = uid("1601", 1)
    embed_kb_bf = uid("1601", 2)
    bf_lines.append(f'\t\t{embed_watch_bf} /* RunatalWatch.app in Embed Watch Content */ = {{isa = PBXBuildFile; fileRef = {prod_watch} /* RunatalWatch.app */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};')
    bf_lines.append(f'\t\t{embed_kb_bf} /* FutharkKeyboard.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {prod_kb} /* FutharkKeyboard.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};')

    # Package references
    pkg_wurda_ref = uid("4001", 1)
    pkg_design_ref = uid("4001", 2)

    def add_pkg_dep(prefix: str, pkg_ref: str, name: str, idx: int) -> tuple[str, str]:
        dep_id = uid(prefix + "A", idx)
        bf_id = uid(prefix + "B", idx)
        bf_lines.append(f'\t\t{bf_id} /* {name} in Frameworks */ = {{isa = PBXBuildFile; productRef = {dep_id} /* {name} */; }};')
        return dep_id, bf_id

    ios_w_dep, ios_w_bf = add_pkg_dep("41", pkg_wurda_ref, "Wurda", 1)
    ios_d_dep, ios_d_bf = add_pkg_dep("41", pkg_design_ref, "WurdaDesign", 2)
    ios_du_dep, ios_du_bf = add_pkg_dep("41", pkg_design_ref, "WurdaDesignUI", 3)
    ios_m_dep, ios_m_bf = add_pkg_dep("41", pkg_design_ref, "WurdaMapUI", 4)

    mac_w_dep, mac_w_bf = add_pkg_dep("42", pkg_wurda_ref, "Wurda", 1)
    mac_d_dep, mac_d_bf = add_pkg_dep("42", pkg_design_ref, "WurdaDesign", 2)
    mac_du_dep, mac_du_bf = add_pkg_dep("42", pkg_design_ref, "WurdaDesignUI", 3)
    mac_m_dep, mac_m_bf = add_pkg_dep("42", pkg_design_ref, "WurdaMapUI", 4)

    watch_w_dep, watch_w_bf = add_pkg_dep("43", pkg_wurda_ref, "Wurda", 1)
    watch_d_dep, watch_d_bf = add_pkg_dep("43", pkg_design_ref, "WurdaDesign", 2)

    test_w_dep, test_w_bf = add_pkg_dep("44", pkg_wurda_ref, "Wurda", 1)
    test_d_dep, test_d_bf = add_pkg_dep("44", pkg_design_ref, "WurdaDesign", 2)
    test_m_dep, test_m_bf = add_pkg_dep("44", pkg_design_ref, "WurdaMapUI", 3)

    # Target IDs
    t_ios = uid("5001", 1)
    t_mac = uid("5001", 2)
    t_watch = uid("5001", 3)
    t_kb = uid("5001", 4)
    t_tests = uid("5001", 5)
    t_uitests = uid("5001", 6)

    # Dependencies (iOS embeds Watch and Keyboard; UITests targets iOS)
    cp_watch_proxy = uid("5101", 1)
    cp_watch_dep = uid("5101", 2)
    cp_kb_proxy = uid("5101", 3)
    cp_kb_dep = uid("5101", 4)
    cp_ios_proxy = uid("5101", 5)
    cp_ios_dep = uid("5101", 6)

    # Groups
    g_root = uid("6001", 1)
    g_shared = uid("6001", 2)
    g_core = uid("6001", 3)
    g_views = uid("6001", 4)
    g_res = uid("6001", 5)
    g_ios = uid("6001", 6)
    g_mac = uid("6001", 7)
    g_watch = uid("6001", 8)
    g_tests = uid("6001", 9)
    g_products = uid("6001", 10)
    proj_id = uid("7001", 1)

    def join_ids(ids: list[str]) -> str:
        return "\n".join(f"\t\t\t\t{i}," for i in ids)

    return f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(bf_lines)}
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		{cp_watch_proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {proj_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {t_watch};
			remoteInfo = RunatalWatch;
		}};
		{cp_kb_proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {proj_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {t_kb};
			remoteInfo = FutharkKeyboard;
		}};
		{cp_ios_proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {proj_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {t_ios};
			remoteInfo = Runatal;
		}};
/* End PBXContainerItemProxy section */

/* Begin PBXCopyFilesBuildPhase section */
		{uid("5201", 1)} /* Embed Watch Content */ = {{
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "$(CONTENTS_FOLDER_PATH)/Watch";
			dstSubfolderSpec = 16;
			files = (
				{embed_watch_bf} /* RunatalWatch.app in Embed Watch Content */,
			);
			name = "Embed Watch Content";
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5201", 2)} /* Embed Foundation Extensions */ = {{
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "";
			dstSubfolderSpec = 13;
			files = (
				{embed_kb_bf} /* FutharkKeyboard.appex in Embed Foundation Extensions */,
			);
			name = "Embed Foundation Extensions";
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXCopyFilesBuildPhase section */

/* Begin PBXFileReference section */
{chr(10).join(fr_lines)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{uid("5301", 1)} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{ios_w_bf},
				{ios_d_bf},
				{ios_du_bf},
				{ios_m_bf},
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5301", 2)} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{mac_w_bf},
				{mac_d_bf},
				{mac_du_bf},
				{mac_m_bf},
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5301", 3)} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{watch_w_bf},
				{watch_d_bf},
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5301", 4)} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5301", 5)} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{test_w_bf},
				{test_d_bf},
				{test_m_bf},
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5301", 6)} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = ();
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{g_root} = {{
			isa = PBXGroup;
			children = (
				{g_shared} /* Shared */,
				{g_ios} /* iOS */,
				{g_mac} /* macOS */,
				{g_watch} /* watchOS */,
				{g_tests} /* Tests */,
				{ios_assets_ref},
				{watch_assets_ref},
				{packs_ref},
				{photos_ref},
				{map_ref},
				{ui_test_file_ref},
				{kb_wurda_font_ref},
				{kb_font_ref},
				{kb_plist_ref},
{join_ids([kb_refs[n] for _, n in KEYBOARD_SOURCES])}
				{g_products} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{g_shared} /* Shared */ = {{
			isa = PBXGroup;
			children = (
				{g_core} /* Core */,
				{g_views} /* Views */,
				{g_res} /* Resources */,
			);
			path = Shared;
			sourceTree = "<group>";
		}};
		{g_core} /* Core */ = {{
			isa = PBXGroup;
			children = (
{join_ids([core_refs[n] for n in SHARED_CORE + MAP_CORE])}
			);
			path = Core;
			sourceTree = "<group>";
		}};
		{g_views} /* Views */ = {{
			isa = PBXGroup;
			children = (
{join_ids([view_refs[n] for n in SHARED_VIEWS + MAP_VIEWS])}
			);
			path = Views;
			sourceTree = "<group>";
		}};
		{g_res} /* Resources */ = {{
			isa = PBXGroup;
			children = (
{join_ids([res_refs[n] for n in SHARED_RESOURCES])}
			);
			path = Resources;
			sourceTree = "<group>";
		}};
		{g_ios} /* iOS */ = {{
			isa = PBXGroup;
			children = (
				{ios_app_ref},
			);
			path = Platforms/iOS;
			sourceTree = "<group>";
		}};
		{g_mac} /* macOS */ = {{
			isa = PBXGroup;
			children = (
				{mac_app_ref},
				{mac_entitlements_ref},
			);
			path = Platforms/macOS;
			sourceTree = "<group>";
		}};
		{g_watch} /* watchOS */ = {{
			isa = PBXGroup;
			children = (
				{watch_app_ref},
			);
			path = Platforms/watchOS;
			sourceTree = "<group>";
		}};
		{g_tests} /* Tests */ = {{
			isa = PBXGroup;
			children = (
				{test_file_ref},
				{test_photo_file_ref},
			);
			path = Tests/RunatalTests;
			sourceTree = "<group>";
		}};
		{g_products} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{prod_ios},
				{prod_mac},
				{prod_watch},
				{prod_kb},
				{prod_tests},
				{prod_uitests},
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{t_ios} /* Runatal */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("8001", 1)};
			buildPhases = (
				{uid("5401", 1)} /* Sources */,
				{uid("5301", 1)} /* Frameworks */,
				{uid("5501", 1)} /* Resources */,
				{uid("5201", 2)} /* Embed Foundation Extensions */,
				{uid("5201", 1)} /* Embed Watch Content */,
			);
			buildRules = ();
			dependencies = (
				{cp_kb_dep},
				{cp_watch_dep},
			);
			name = Runatal;
			packageProductDependencies = (
				{ios_w_dep},
				{ios_d_dep},
				{ios_du_dep},
				{ios_m_dep},
			);
			productName = Runatal;
			productReference = {prod_ios};
			productType = "com.apple.product-type.application";
		}};
		{t_mac} /* RunatalMac */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("8001", 2)};
			buildPhases = (
				{uid("5401", 2)} /* Sources */,
				{uid("5301", 2)} /* Frameworks */,
				{uid("5501", 2)} /* Resources */,
			);
			buildRules = ();
			dependencies = ();
			name = RunatalMac;
			packageProductDependencies = (
				{mac_w_dep},
				{mac_d_dep},
				{mac_du_dep},
				{mac_m_dep},
			);
			productName = Runatal;
			productReference = {prod_mac};
			productType = "com.apple.product-type.application";
		}};
		{t_watch} /* RunatalWatch */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("8001", 3)};
			buildPhases = (
				{uid("5401", 3)} /* Sources */,
				{uid("5301", 3)} /* Frameworks */,
				{uid("5501", 3)} /* Resources */,
			);
			buildRules = ();
			dependencies = ();
			name = RunatalWatch;
			packageProductDependencies = (
				{watch_w_dep},
				{watch_d_dep},
			);
			productName = RunatalWatch;
			productReference = {prod_watch};
			productType = "com.apple.product-type.application";
		}};
		{t_kb} /* FutharkKeyboard */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("8001", 4)};
			buildPhases = (
				{uid("5401", 4)} /* Sources */,
				{uid("5301", 4)} /* Frameworks */,
				{uid("5501", 4)} /* Resources */,
			);
			buildRules = ();
			dependencies = ();
			name = FutharkKeyboard;
			packageProductDependencies = ();
			productName = FutharkKeyboard;
			productReference = {prod_kb};
			productType = "com.apple.product-type.app-extension";
		}};
		{t_tests} /* RunatalTests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("8001", 5)};
			buildPhases = (
				{uid("5401", 5)} /* Sources */,
				{uid("5301", 5)} /* Frameworks */,
				{uid("5501", 5)} /* Resources */,
			);
			buildRules = ();
			dependencies = ();
			name = RunatalTests;
			packageProductDependencies = (
				{test_w_dep},
				{test_d_dep},
				{test_m_dep},
			);
			productName = RunatalTests;
			productReference = {prod_tests};
			productType = "com.apple.product-type.bundle.unit-test";
		}};
		{t_uitests} /* RunatalUITests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("8001", 6)};
			buildPhases = (
				{uid("5401", 6)} /* Sources */,
				{uid("5301", 6)} /* Frameworks */,
				{uid("5501", 6)} /* Resources */,
			);
			buildRules = ();
			dependencies = (
				{cp_ios_dep},
			);
			name = RunatalUITests;
			packageProductDependencies = ();
			productName = RunatalUITests;
			productReference = {prod_uitests};
			productType = "com.apple.product-type.bundle.ui-testing";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{proj_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 2700;
				LastUpgradeCheck = 2700;
			}};
			buildConfigurationList = {uid("8001", 0)};
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {g_root};
			packageReferences = (
				{pkg_wurda_ref} /* XCRemoteSwiftPackageReference "wurda-swift" */,
				{pkg_design_ref} /* XCRemoteSwiftPackageReference "wurda-design" */,
			);
			productRefGroup = {g_products};
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{t_ios},
				{t_mac},
				{t_watch},
				{t_kb},
				{t_tests},
				{t_uitests},
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{uid("5501", 1)} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(ios_res_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5501", 2)} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(mac_res_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5501", 3)} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(watch_res_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5501", 4)} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(kb_res_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5501", 5)} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = ();
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5501", 6)} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = ();
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{uid("5401", 1)} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(ios_src_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5401", 2)} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(mac_src_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5401", 3)} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(watch_src_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5401", 4)} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(kb_src_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5401", 5)} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(test_src_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{uid("5401", 6)} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{join_ids(uitest_src_bfs)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		{cp_watch_dep} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {t_watch};
			targetProxy = {cp_watch_proxy};
		}};
		{cp_kb_dep} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {t_kb};
			targetProxy = {cp_kb_proxy};
		}};
		{cp_ios_dep} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {t_ios};
			targetProxy = {cp_ios_proxy};
		}};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
		{uid("8100", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				COPY_PHASE_STRIP = NO;
				CURRENT_PROJECT_VERSION = 16;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				MARKETING_VERSION = 2.1.1;
				ONLY_ACTIVE_ARCH = YES;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 6.0;
			}};
			name = Debug;
		}};
		{uid("8100", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				COPY_PHASE_STRIP = YES;
				CURRENT_PROJECT_VERSION = 16;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				MARKETING_VERSION = 2.1.1;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
				SWIFT_VERSION = 6.0;
			}};
			name = Release;
		}};
		{uid("8101", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal;
				PRODUCT_NAME = Runatal;
				SDKROOT = iphoneos;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Debug;
		}};
		{uid("8101", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal;
				PRODUCT_NAME = Runatal;
				SDKROOT = iphoneos;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Release;
		}};
		{uid("8102", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ARCHS = "$(ARCHS_STANDARD)";
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_ENTITLEMENTS = Platforms/macOS/RunatalMac.entitlements;
				CODE_SIGN_STYLE = Automatic;
				COMBINE_HIDPI_IMAGES = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.reference";
				MACOSX_DEPLOYMENT_TARGET = 14.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal;
				PRODUCT_NAME = Runatal;
				SDKROOT = macosx;
			}};
			name = Debug;
		}};
		{uid("8102", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ARCHS = "arm64 x86_64";
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_ENTITLEMENTS = Platforms/macOS/RunatalMac.entitlements;
				CODE_SIGN_STYLE = Automatic;
				COMBINE_HIDPI_IMAGES = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.reference";
				MACOSX_DEPLOYMENT_TARGET = 14.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal;
				PRODUCT_NAME = Runatal;
				SDKROOT = macosx;
			}};
			name = Release;
		}};
		{uid("8103", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				"EXCLUDED_ARCHS[sdk=watchsimulator*]" = x86_64;
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				INFOPLIST_KEY_WKCompanionAppBundleIdentifier = Andskur.Runatal;
				INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp = YES;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal.watchkitapp;
				PRODUCT_NAME = RunatalWatch;
				SDKROOT = watchos;
				SKIP_INSTALL = YES;
				TARGETED_DEVICE_FAMILY = 4;
				WATCHOS_DEPLOYMENT_TARGET = 27.0;
			}};
			name = Debug;
		}};
		{uid("8103", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				"EXCLUDED_ARCHS[sdk=watchsimulator*]" = x86_64;
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				INFOPLIST_KEY_WKCompanionAppBundleIdentifier = Andskur.Runatal;
				INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp = YES;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal.watchkitapp;
				PRODUCT_NAME = RunatalWatch;
				SDKROOT = watchos;
				SKIP_INSTALL = YES;
				TARGETED_DEVICE_FAMILY = 4;
				WATCHOS_DEPLOYMENT_TARGET = 27.0;
			}};
			name = Release;
		}};
		{uid("8104", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = "futhark keyboard/Info.plist";
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal.futhark-keyboard;
				PRODUCT_NAME = FutharkKeyboard;
				SDKROOT = iphoneos;
				SKIP_INSTALL = YES;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Debug;
		}};
		{uid("8104", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = "futhark keyboard/Info.plist";
				INFOPLIST_KEY_CFBundleDisplayName = Runatal;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.Runatal.futhark-keyboard;
				PRODUCT_NAME = FutharkKeyboard;
				SDKROOT = iphoneos;
				SKIP_INSTALL = YES;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Release;
		}};
		{uid("8105", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				MACOSX_DEPLOYMENT_TARGET = 14.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.RunatalTests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = macosx;
			}};
			name = Debug;
		}};
		{uid("8105", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				MACOSX_DEPLOYMENT_TARGET = 14.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.RunatalTests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = macosx;
			}};
			name = Release;
		}};
		{uid("8106", 1)} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.RunatalUITests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = iphoneos;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_TARGET_NAME = Runatal;
			}};
			name = Debug;
		}};
		{uid("8106", 2)} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				PRODUCT_BUNDLE_IDENTIFIER = Andskur.RunatalUITests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = iphoneos;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_TARGET_NAME = Runatal;
			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{uid("8001", 0)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8100", 1)} /* Debug */,
				{uid("8100", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{uid("8001", 1)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8101", 1)} /* Debug */,
				{uid("8101", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{uid("8001", 2)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8102", 1)} /* Debug */,
				{uid("8102", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{uid("8001", 3)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8103", 1)} /* Debug */,
				{uid("8103", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{uid("8001", 4)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8104", 1)} /* Debug */,
				{uid("8104", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{uid("8001", 5)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8105", 1)} /* Debug */,
				{uid("8105", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{uid("8001", 6)} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{uid("8106", 1)} /* Debug */,
				{uid("8106", 2)} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */

/* Begin XCRemoteSwiftPackageReference section */
		{pkg_wurda_ref} /* XCRemoteSwiftPackageReference "wurda-swift" */ = {{
			isa = XCRemoteSwiftPackageReference;
			repositoryURL = "https://github.com/wurdanet/wurda-swift.git";
			requirement = {{
				kind = exactVersion;
				version = 0.15.1;
			}};
		}};
		{pkg_design_ref} /* XCRemoteSwiftPackageReference "wurda-design" */ = {{
			isa = XCRemoteSwiftPackageReference;
			repositoryURL = "https://github.com/wurdanet/wurda-design.git";
			requirement = {{
				kind = exactVersion;
				version = 0.3.1;
			}};
		}};
/* End XCRemoteSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
		{ios_w_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_wurda_ref};
			productName = Wurda;
		}};
		{ios_d_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaDesign;
		}};
		{ios_du_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaDesignUI;
		}};
		{ios_m_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaMapUI;
		}};
		{mac_w_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_wurda_ref};
			productName = Wurda;
		}};
		{mac_d_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaDesign;
		}};
		{mac_du_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaDesignUI;
		}};
		{mac_m_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaMapUI;
		}};
		{watch_w_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_wurda_ref};
			productName = Wurda;
		}};
		{watch_d_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaDesign;
		}};
		{test_w_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_wurda_ref};
			productName = Wurda;
		}};
		{test_d_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaDesign;
		}};
		{test_m_dep} = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_design_ref};
			productName = WurdaMapUI;
		}};
/* End XCSwiftPackageProductDependency section */
	}};
	rootObject = {proj_id} /* Project object */;
}}
"""


if __name__ == "__main__":
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(build_pbxproj(), encoding="utf-8")
    print(f"wrote {OUT}")
