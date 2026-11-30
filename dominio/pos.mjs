export const paymentLabels = { efectivo: 'Efectivo', tarjeta: 'Tarjeta', transferencia: 'Transferencia' };
export const buyerIdLabels = { CC: 'Cédula de ciudadanía', NIT: 'NIT', CE: 'Cédula de extranjería', PA: 'Pasaporte', TI: 'Tarjeta de identidad', RC: 'Registro civil', PPT: 'Permiso por protección temporal', OTRO: 'Otro documento' };

export const billingDefaults = {
  legalName: '', taxId: '', address: '', city: '', phone: '', email: '', branch: '', responsibilities: '',
  cashier: '', prefix: 'POS', start: 1, footer: '', paper: '80', showSku: true, showLogo: false
};

export const requiredIssuerFields = ['legalName', 'taxId', 'address', 'city'];
