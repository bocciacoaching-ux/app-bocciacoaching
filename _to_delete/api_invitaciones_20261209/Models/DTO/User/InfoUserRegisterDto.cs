namespace BocciaCoaching.Models.DTO.User
{
    public class InfoUserRegisterDto
    {
        public InfoUserRegisterDto()
        {
            Name = string.Empty;
            Email = string.Empty;
            Password = string.Empty;
            Region = string.Empty;
            Rol = Guid.Empty;
            Category = string.Empty;


        }
        public string Name { get; set; }
        public string Email { get; set; }
        public string Region { get; set; }
        /// <summary>ES: País ISO 3166-1 alfa-2 elegido en el registro (opcional; tiene prioridad sobre Region).</summary>
        public string? CountryCode { get; set; }
        public string Password { get; set; }
        public Guid Rol { get; set; }
        public string? Category { get; set;}

    }
}
