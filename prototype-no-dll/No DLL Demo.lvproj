<?xml version='1.0' encoding='UTF-8'?>
<Project Type="Project" LVVersion="26008000">
	<Item Name="My Computer" Type="My Computer">
		<Property Name="server.app.propertiesEnabled" Type="Bool">true</Property>
		<Property Name="server.control.propertiesEnabled" Type="Bool">true</Property>
		<Property Name="server.tcp.enabled" Type="Bool">false</Property>
		<Property Name="server.tcp.port" Type="Int">0</Property>
		<Property Name="server.vi.callsEnabled" Type="Bool">true</Property>
		<Property Name="server.vi.propertiesEnabled" Type="Bool">true</Property>
		<Property Name="specify.custom.address" Type="Bool">false</Property>
		<Item Name="Color Picker.lvlib" Type="Library" URL="../../source/Color Picker/Color Picker.lvlib"/>
		<Item Name="No DLL Demo.vi" Type="VI" URL="../No DLL Demo.vi"/>
		<Item Name="Pick Color No DLL.vi" Type="VI" URL="../Pick Color No DLL.vi"/>
		<Item Name="picker.html" Type="Document" URL="../picker.html"/>
		<Item Name="WebView2Loader.dll" Type="Document" URL="../WebView2/runtimes/win-x64/native/WebView2Loader.dll"/>
		<Item Name="Dependencies" Type="Dependencies"/>
		<Item Name="Build Specifications" Type="Build">
			<Item Name="No DLL Demo" Type="EXE">
				<Property Name="App_INI_aliasGUID" Type="Str">{FCC7DBE3-B127-41A3-80E2-BFC4CDBEECCB}</Property>
				<Property Name="App_INI_GUID" Type="Str">{070988A0-BD4C-43AE-AFF4-A4E8F518F84B}</Property>
				<Property Name="App_serverConfig.httpPort" Type="Int">8002</Property>
				<Property Name="App_serverType" Type="Int">0</Property>
				<Property Name="Bld_buildCacheID" Type="Str">{2F8460B4-057F-490A-A784-D1ED6C2AC1A5}</Property>
				<Property Name="Bld_buildSpecName" Type="Str">No DLL Demo</Property>
				<Property Name="Bld_excludeLibraryItems" Type="Bool">true</Property>
				<Property Name="Bld_excludePolymorphicVIs" Type="Bool">true</Property>
				<Property Name="Bld_excludeTypedefs" Type="Bool">true</Property>
				<Property Name="Bld_localDestDir" Type="Path">../prototype-no-dll/builds</Property>
				<Property Name="Bld_localDestDirType" Type="Str">relativeToCommon</Property>
				<Property Name="Bld_modifyLibraryFile" Type="Bool">true</Property>
				<Property Name="Bld_previewCacheID" Type="Str">{ADC42340-E80B-43D7-AE1C-57C4D9AD4E5A}</Property>
				<Property Name="Bld_version.major" Type="Int">1</Property>
				<Property Name="Destination[0].destName" Type="Str">NoDllDemo.exe</Property>
				<Property Name="Destination[0].path" Type="Path">../prototype-no-dll/builds/NoDllDemo.exe</Property>
				<Property Name="Destination[0].preserveHierarchy" Type="Bool">true</Property>
				<Property Name="Destination[0].type" Type="Str">App</Property>
				<Property Name="Destination[1].destName" Type="Str">Support Directory</Property>
				<Property Name="Destination[1].path" Type="Path">../prototype-no-dll/builds/data</Property>
				<Property Name="Destination[2].destName" Type="Str">Beside the exe</Property>
				<Property Name="Destination[2].path" Type="Path">../prototype-no-dll/builds</Property>
				<Property Name="Destination[3].destName" Type="Str">WebView2 loader</Property>
				<Property Name="Destination[3].path" Type="Path">../prototype-no-dll/builds/data/runtimes/win-x64/native</Property>
				<Property Name="DestinationCount" Type="Int">4</Property>
				<Property Name="Source[0].itemID" Type="Str">{754E725F-8405-49D2-B4C7-8F90F5993C73}</Property>
				<Property Name="Source[0].type" Type="Str">Container</Property>
				<Property Name="Source[1].destinationIndex" Type="Int">0</Property>
				<Property Name="Source[1].itemID" Type="Ref">/My Computer/No DLL Demo.vi</Property>
				<Property Name="Source[1].sourceInclusion" Type="Str">TopLevel</Property>
				<Property Name="Source[1].type" Type="Str">VI</Property>
				<Property Name="Source[2].destinationIndex" Type="Int">2</Property>
				<Property Name="Source[2].itemID" Type="Ref">/My Computer/picker.html</Property>
				<Property Name="Source[2].sourceInclusion" Type="Str">Include</Property>
				<Property Name="Source[3].destinationIndex" Type="Int">3</Property>
				<Property Name="Source[3].itemID" Type="Ref">/My Computer/WebView2Loader.dll</Property>
				<Property Name="Source[3].sourceInclusion" Type="Str">Include</Property>
				<Property Name="SourceCount" Type="Int">4</Property>
				<Property Name="TgtF_internalName" Type="Str">No DLL Demo</Property>
				<Property Name="TgtF_productName" Type="Str">No DLL Demo</Property>
				<Property Name="TgtF_targetfileGUID" Type="Str">{347CE6D6-194C-424F-A234-EDE94B96267F}</Property>
				<Property Name="TgtF_targetfileName" Type="Str">NoDllDemo.exe</Property>
			</Item>
		</Item>
	</Item>
</Project>
