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
		<Item Name="Color Picker Example.vi" Type="VI" URL="../Third Party/Examples/Color Picker Example.vi"/>
		<Item Name="Color Picker.lvlib" Type="Library" URL="../Third Party/Color Picker/Color Picker.lvlib"/>
		<Item Name="Dependencies" Type="Dependencies"/>
		<Item Name="Build Specifications" Type="Build">
			<Item Name="Color Picker Example" Type="EXE">
				<Property Name="App_INI_aliasGUID" Type="Str">{8D6176C5-8344-4C66-B41F-7AF911E58613}</Property>
				<Property Name="App_INI_GUID" Type="Str">{66BED2C2-C509-42D9-826C-E1CAE8A8E9DA}</Property>
				<Property Name="App_serverConfig.httpPort" Type="Int">8002</Property>
				<Property Name="App_serverType" Type="Int">0</Property>
				<Property Name="Bld_buildCacheID" Type="Str">{C0E208C8-CB4C-47AB-AA79-097767F69459}</Property>
				<Property Name="Bld_buildSpecName" Type="Str">Color Picker Example</Property>
				<Property Name="Bld_excludeLibraryItems" Type="Bool">true</Property>
				<Property Name="Bld_excludePolymorphicVIs" Type="Bool">true</Property>
				<Property Name="Bld_excludeTypedefs" Type="Bool">true</Property>
				<Property Name="Bld_localDestDir" Type="Path">exe</Property>
				<Property Name="Bld_localDestDirType" Type="Str">relativeToCommon</Property>
				<Property Name="Bld_modifyLibraryFile" Type="Bool">true</Property>
				<Property Name="Bld_previewCacheID" Type="Str">{EDD03379-1209-4B98-8E3A-08DC40F73F0D}</Property>
				<Property Name="Bld_version.major" Type="Int">1</Property>
				<Property Name="Destination[0].destName" Type="Str">ColorPickerExample.exe</Property>
				<Property Name="Destination[0].path" Type="Path">exe/ColorPickerExample.exe</Property>
				<Property Name="Destination[0].type" Type="Str">App</Property>
				<Property Name="Destination[1].destName" Type="Str">Support Directory</Property>
				<Property Name="Destination[1].path" Type="Path">exe/data</Property>
				<Property Name="DestinationCount" Type="Int">2</Property>
				<Property Name="Source[0].itemID" Type="Str">{C96A21DF-F826-499A-B922-69394E1952EA}</Property>
				<Property Name="Source[0].type" Type="Str">Container</Property>
				<Property Name="Source[1].destinationIndex" Type="Int">0</Property>
				<Property Name="Source[1].itemID" Type="Ref">/My Computer/Color Picker Example.vi</Property>
				<Property Name="Source[1].sourceInclusion" Type="Str">TopLevel</Property>
				<Property Name="Source[1].type" Type="Str">VI</Property>
				<Property Name="SourceCount" Type="Int">2</Property>
				<Property Name="TgtF_internalName" Type="Str">Color Picker Example</Property>
				<Property Name="TgtF_productName" Type="Str">Color Picker Example</Property>
				<Property Name="TgtF_targetfileGUID" Type="Str">{06D6E9E7-7FAC-4134-95F3-8F590B46270A}</Property>
				<Property Name="TgtF_targetfileName" Type="Str">ColorPickerExample.exe</Property>
			</Item>
		</Item>
	</Item>
</Project>
