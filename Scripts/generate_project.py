#!/usr/bin/env python3
"""Generate a deterministic native .xcodeproj with no external dependencies."""
from pathlib import Path
import hashlib
import json

ROOT = Path(__file__).resolve().parent.parent
objects = {}
def uid(name): return hashlib.sha1(name.encode()).hexdigest()[:24].upper()
def add(name, value):
    key = uid(name); objects[key] = value; return key
def q(value): return json.dumps(str(value))
def ref(path, filetype):
    return add('ref:'+path, f'isa = PBXFileReference; lastKnownFileType = {filetype}; path = {q(path)}; sourceTree = "<group>";')
def build(path, reference):
    return add('build:'+path, f'isa = PBXBuildFile; fileRef = {reference};')
def group(name, children, path=None):
    extra = f'path = {q(path)};' if path else f'name = {q(name)};'
    return add('group:'+name, f'isa = PBXGroup; children = ({", ".join(children)},); {extra} sourceTree = "<group>";')
def config_list(name, base):
    configs = []
    for mode in ['Debug','Release']:
        settings = dict(base)
        settings.update({'SWIFT_OPTIMIZATION_LEVEL': '-Onone' if mode == 'Debug' else '-O',
                         'DEBUG_INFORMATION_FORMAT': 'dwarf' if mode == 'Debug' else 'dwarf-with-dsym'})
        if mode == 'Debug': settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = 'DEBUG $(inherited)'
        content = ' '.join(f'{k} = {q(v)};' for k,v in settings.items())
        configs.append(add(f'config:{name}:{mode}',f'isa = XCBuildConfiguration; buildSettings = {{{content}}}; name = {mode};'))
    return add('configlist:'+name,f'isa = XCConfigurationList; buildConfigurations = ({", ".join(configs)},); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
def phase(name, kind, files):
    return add('phase:'+name,f'isa = PBX{kind}BuildPhase; buildActionMask = 2147483647; files = ({", ".join(files)}); runOnlyForDeploymentPostprocessing = 0;')

app_builds=[]; core_builds=[]; ui_builds=[]; groups=[]
for folder in ['App','GameCore','GameRender','Input','Services','TinyHeistTests','TinyHeistUITests']:
    refs=[]
    for path in sorted((ROOT/folder).glob('*.swift')):
        relative=path.relative_to(ROOT).as_posix()
        reference=ref(relative,'sourcecode.swift'); refs.append(reference)
        destination=core_builds if folder == 'TinyHeistTests' else ui_builds if folder == 'TinyHeistUITests' else app_builds
        destination.append(build(relative,reference))
    groups.append(group(folder,refs))
resource=ref('GameData','folder'); groups.append(resource)
plist=ref('App/Info.plist','text.plist.xml'); groups.append(plist)
products=[]
for name,kind in [('TinyHeist.app','wrapper.application'),('TinyHeistTests.xctest','wrapper.cfbundle'),('TinyHeistUITests.xctest','wrapper.cfbundle')]:
    products.append(add('product:'+name,f'isa = PBXFileReference; explicitFileType = {kind}; includeInIndex = 0; path = {q(name)}; sourceTree = BUILT_PRODUCTS_DIR;'))
product_group=group('Products',products); groups.append(product_group)
root_group=group('TinyHeist',groups)
base={'IPHONEOS_DEPLOYMENT_TARGET':'17.0','SDKROOT':'iphoneos','SWIFT_VERSION':'5.0','CLANG_ENABLE_MODULES':'YES','CLANG_ENABLE_OBJC_ARC':'YES','ENABLE_TESTABILITY':'YES','TARGETED_DEVICE_FAMILY':'1','SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','CODE_SIGN_STYLE':'Automatic','SWIFT_STRICT_CONCURRENCY':'complete','GCC_WARN_ABOUT_RETURN_TYPE':'YES_ERROR','CLANG_WARN_DOCUMENTATION_COMMENTS':'YES','ENABLE_USER_SCRIPT_SANDBOXING':'YES'}
project_configs=config_list('Project',base)
app_settings={'PRODUCT_NAME':'$(TARGET_NAME)','PRODUCT_BUNDLE_IDENTIFIER':'com.tinyheist.game','INFOPLIST_FILE':'App/Info.plist','GENERATE_INFOPLIST_FILE':'NO','MARKETING_VERSION':'0.1.0','CURRENT_PROJECT_VERSION':'1','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon'}
# Generated native icon catalog is optional until release polish.
if not (ROOT/'App/Assets.xcassets').exists(): app_settings.pop('ASSETCATALOG_COMPILER_APPICON_NAME')
else:
    asset=ref('App/Assets.xcassets','folder.assetcatalog'); groups.append(asset)
    objects[root_group]=f'isa = PBXGroup; children = ({", ".join(groups)},); name = TinyHeist; sourceTree = "<group>";'
resources=[build('GameData',resource)]
if (ROOT/'App/Assets.xcassets').exists(): resources.append(build('Assets',asset))
app_phases=[phase('AppSources','Sources',app_builds),phase('AppFrameworks','Frameworks',[]),phase('AppResources','Resources',resources)]
app_target=uid('target:App')
project_id=uid('project')
proxy=add('proxy:App',f'isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; remoteGlobalIDString = {app_target}; remoteInfo = TinyHeist;')
dependency=add('dependency:App',f'isa = PBXTargetDependency; target = {app_target}; targetProxy = {proxy};')
app_configs=config_list('App',app_settings)
add('target:App',f'isa = PBXNativeTarget; buildConfigurationList = {app_configs}; buildPhases = ({", ".join(app_phases)},); buildRules = (); dependencies = (); name = TinyHeist; productName = TinyHeist; productReference = {products[0]}; productType = "com.apple.product-type.application";')
targets=[app_target]
for index,(name,builds,ptype) in enumerate([('TinyHeistTests',core_builds,'unit-test'),('TinyHeistUITests',ui_builds,'ui-testing')],1):
    settings={'PRODUCT_NAME':'$(TARGET_NAME)','PRODUCT_BUNDLE_IDENTIFIER':'com.tinyheist.'+name.lower(),'GENERATE_INFOPLIST_FILE':'YES','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks @loader_path/Frameworks'}
    if ptype=='unit-test': settings.update({'TEST_HOST':'$(BUILT_PRODUCTS_DIR)/TinyHeist.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/TinyHeist','BUNDLE_LOADER':'$(TEST_HOST)'})
    else: settings['TEST_TARGET_NAME']='TinyHeist'
    configs=config_list(name,settings)
    phases=[phase(name+'Sources','Sources',builds),phase(name+'Frameworks','Frameworks',[]),phase(name+'Resources','Resources',[])]
    target=add('target:'+name,f'isa = PBXNativeTarget; buildConfigurationList = {configs}; buildPhases = ({", ".join(phases)},); buildRules = (); dependencies = ({dependency},); name = {name}; productName = {name}; productReference = {products[index]}; productType = "com.apple.product-type.bundle.{ptype}";')
    targets.append(target)
attributes=f'LastUpgradeCheck = 1600; TargetAttributes = {{{targets[1]} = {{TestTargetID = {app_target};}}; {targets[2]} = {{TestTargetID = {app_target};}};}};'
add('project',f'isa = PBXProject; attributes = {{{attributes}}}; buildConfigurationList = {project_configs}; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base); mainGroup = {root_group}; productRefGroup = {product_group}; projectDirPath = ""; projectRoot = ""; targets = ({", ".join(targets)},);')
project=ROOT/'TinyHeist.xcodeproj'; project.mkdir(exist_ok=True)
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{\narchiveVersion = 1; classes = {}; objectVersion = 56;\nobjects = {\n'+ '\n'.join(f'{k} = {{{v}}};' for k,v in sorted(objects.items()))+f'\n}}; rootObject = {project_id};\n}}\n')
scheme=project/'xcshareddata/xcschemes'; scheme.mkdir(parents=True,exist_ok=True)
def reference(target,name,product): return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:TinyHeist.xcodeproj"/>'
app_ref=reference(targets[0],'TinyHeist','TinyHeist.app')
test_refs=''.join(f'<TestableReference skipped="NO">{reference(targets[i],name,name+".xctest")}</TestableReference>' for i,name in [(1,'TinyHeistTests'),(2,'TinyHeistUITests')])
(scheme/'TinyHeist.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app_ref}</BuildActionEntry></BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables>{test_refs}</Testables></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>''')
print('Generated TinyHeist.xcodeproj and shared TinyHeist scheme.')
