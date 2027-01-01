module.exports = {
    flowFile: "flows.json",
    flowFilePretty: true,

    logging: {
        console: {
            level: "warn",
        },
    },

    contextStorage: {
        default: {
            module: "localfilesystem",
        },
    },

    editorTheme: {
        theme: "dark-scroll",
        tours: false,
        projects: {
            enabled: true,
        },
    },

    nodeMessageBufferMaxLength: 1000,
};
