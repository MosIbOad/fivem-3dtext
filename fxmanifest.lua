fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'fivem-3dtext'
author 'MosIbOad'
description 'Standalone, high-performance 3D TextLabel system with async LOS & frustum culling'
version '1.0.0'

shared_scripts {
    'shared/config.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    'server/main.lua'
}

exports {
    'CreateLabel',
    'UpdateLabel',
    'DeleteLabel',
    'GetLabel'
}

server_exports {
    'CreateLabel',
    'UpdateLabel',
    'DeleteLabel',
    'GetLabel',
    'GetAllLabels'
}