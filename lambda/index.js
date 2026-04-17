exports.handler = async () => {
    console.log("Hola desde Lambda con Terraform");

    return {
        statusCode: 200,
        body: JSON.stringify({
            message: "Lambda creada con Terraform"
        }),
    };
};